require "stringio"
require_relative "../pickup/update"
require_relative "update"

module Cascade
  class Context
    attr_reader :steps, :logs, :reports, :request_id, :fault
    def initialize(mode, crash:, request_id:)
      @mode, @crash, @request_id = mode, crash, request_id
      @steps, @reports = [], []
      @logs = StringIO.new
      @logger = Logger.new(@logs)
      @reporter = ActiveSupport::ErrorReporter.new
      @reporter.subscribe(self)
    end
    def atomic? = @mode == :atomic
    def partial? = @mode == :partial
    def log_only? = %i[joined savepoint].include?(@mode)
    def savepoint? = @mode != :joined
    def step(name) = steps << name
    def internal_failure = Failure.new(:internal_error, nil, "Pickup update failed")

    def forward(layer, failure, cause: nil)
      @logger.error("#{request_id} #{layer} #{failure.code} #{cause&.class}") if log_only?
      failure
    end

    def check_provider_price
      return unless @crash == :rate_crash
      nil.fetch(:cents) # simulated unexpected bug for an otherwise valid day-9 rate
    rescue NoMethodError => e
      @fault = e
      raise
    end

    def check_estimate
      return unless @crash == :estimate_crash
      nil.fetch(:estimate)
    rescue NoMethodError => e
      @fault = e
      raise
    end

    def observe_request(&block)
      @reporter.record(context: { request_id: }, &block)
    end

    def notify_error(error, handled:)
      @reporter.report(error, handled:, context: { request_id: })
    end

    # Active Support subscriber callback.
    def report(error, handled:, severity:, context:, **)
      reports << { original: error.equal?(fault), type: error.class.name, handled:,
                   origin: error.backtrace_locations.first.label, request_id: context.fetch(:request_id) }
    end
  end
end

class CascadeReservationsController < ActionController::API
  def update
    trial = request.env.fetch("cascade.trial")
    failure = trial.observe_request do
      Cascade::UpdateReservation.new(trial).call(params.fetch(:id), params.fetch(:rate))
    end
    saved = failure ? (trial.atomic? ? "none" : "partial") : "all"
    status = failure ? (failure.code == :invalid_rate ? 422 : 500) : 200
    render json: { saved:, error: failure&.to_h, request_id: trial.request_id }, status:
  rescue StandardError
    raise unless trial&.atomic?
    # The request observer has already reported and re-raised this fault.
    render json: { saved: "none", error: trial.internal_failure.to_h, request_id: trial.request_id }, status: 500
  end

  def show
    reservation = Reservation.find(params.fetch(:id))
    plan = Pickup::Plan.find_by!(reservation_id: reservation.id)
    render json: { days: reservation.days, rates: Cascade::Rate.where(reservation_id: reservation.id).order(:days).pluck(:days, :cents),
                   estimate: reservation.estimate_cents, helmets: plan.extras.find_by!(kind: "helmet").quantity,
                   status: reservation.status }
  end
end
