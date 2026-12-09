module Cascade
  Failure = Data.define(:code, :field, :message)
  class Rejected < StandardError
    attr_reader :failure
    def initialize(failure)
      @failure = failure
      super(failure.message)
    end
  end

  class Rate < ApplicationRecord
    self.table_name = "reservation_rates"
  end

  # Apply the same two-term edit in every trial. Term 9 fails after other CRUD.
  class EditRates
    def initialize(context)
      @context = context
    end

    def call(reservation, term9)
      @context.step(:rates)
      Rate.transaction(requires_new: @context.savepoint?) do
        rates = Rate.where(reservation_id: reservation.id)
        rates.find_by!(days: 1).update!(cents: 1600)
        rates.find_by!(days: 3).destroy!
        rates.create!(days: 7, cents: 1400)
        raise Rejected.new(Failure.new(:invalid_rate, "rates[9].cents", "Day-9 rate must be between 1000 and 5000 cents")) unless (1000..5000).cover?(term9)
        @context.check_provider_price
        rates.find_by!(days: 9).update!(cents: term9)
      end
      nil
    rescue Rejected => e
      @context.forward(:rates, e.failure)
    rescue StandardError => e
      raise unless @context.log_only?
      @context.forward(:rates, @context.internal_failure, cause: e)
    end
  end

  class UpdatePricing
    def initialize(context)
      @context = context
    end

    def call(reservation, term9)
      @context.step(:pricing)
      Reservation.transaction(requires_new: @context.partial?) do
        failure = EditRates.new(@context).call(reservation, term9)
        if failure
          raise Rejected.new(failure) if @context.partial?
          next @context.forward(:pricing, failure)
        end

        @context.step(:estimate)
        cents = Rate.find_by!(reservation_id: reservation.id, days: 9).cents
        @context.check_estimate
        reservation.update!(estimate_cents: cents * reservation.days)
        nil
      end
    rescue Rejected => e
      e.failure
    rescue StandardError => e
      raise unless @context.log_only?
      @context.forward(:pricing, @context.internal_failure, cause: e)
    end
  end

  class UpdateGear
    def self.call(plan)
      plan.extras.find_by!(kind: "helmet").update!(quantity: 2)
    end
  end

  class UpdateReservation
    def initialize(context)
      @context = context
    end

    def call(id, term9)
      reservation = Reservation.find(id)
      reservation.with_lock do
        @context.step(:parent)
        reservation.update!(days: 9)
        failure = pricing(reservation, term9)
        if failure && @context.atomic?
          raise Rejected.new(failure)
        end
        @context.step(:gear)
        UpdateGear.call(Pickup::Plan.find_by!(reservation_id: id))
        if failure
          @context.forward(:orchestrator, failure)
        else
          @context.step(:confirm)
          reservation.update!(status: "confirmed")
          nil
        end
      end
    rescue Rejected => e
      e.failure
    end

    private

    def pricing(reservation, term9)
      UpdatePricing.new(@context).call(reservation, term9)
    rescue StandardError => e
      raise unless @context.partial?
      @context.notify_error(e, handled: true)
      @context.internal_failure
    end
  end
end
