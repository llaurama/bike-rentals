class ReservationsController < ActionController::API
  rescue_from ActiveRecord::RecordNotFound do
    head :not_found
  end

  def create
    partner = Partner.find(params.expect(:partner_id)) if params.key?(:partner_id)
    optional = params.permit(:external_id, :channel)
    result = Reserve.call(
      bike: Bike.find(params.expect(:bike_id)), rider: Rider.find(params.expect(:rider_id)),
      days: params.expect(:days), channel: optional.fetch(:channel, "online"),
      partner:,
      external_id: optional[:external_id]
    )
    render_reservation(result, :created)
  end

  def collect
    result = FulfillReservation.call(reservation: Reservation.find(params[:id]))
    return refusal(result) if result.failure?

    render json: ReceiptPresenter.new(result.value).as_json, status: :created
  end

  def cancel
    result = CancelReservation.call(reservation: Reservation.find(params[:id]))
    render_reservation(result, :ok)
  end

  private

  def render_reservation(result, status)
    return refusal(result) if result.failure?

    render json: result.value.slice(:id, :status, :channel, :days), status:
  end

  def refusal(result)
    conflict = %i[duplicate unavailable already_cancelled already_collected].include?(result.code)
    render json: { error: result.code }, status: conflict ? :conflict : 422
  end
end
