class RentalsController < ActionController::API
  rescue_from ActiveRecord::RecordNotFound do
    head :not_found
  end

  def show
    receipt(Rental.find(params[:id]))
  end

  def create
    result = Checkout.call(bike: Bike.find(params.expect(:bike_id)),
                           rider: Rider.find(params.expect(:rider_id)), days: params.expect(:days))
    if result.success?
      receipt(result.value, :created)
    else
      render json: { error: result.code }, status: result.code == :unavailable ? :conflict : 422
    end
  end

  def close
    result = ReturnBike.call(rental: Rental.find(params[:id]))
    if result.success?
      receipt(result.value)
    else
      render json: { error: result.code }, status: :conflict
    end
  end

  private

  def receipt(rental, status = :ok)
    render json: { id: rental.id, bike: rental.bike.code, rider: rental.rider.name,
                   days: rental.days, amount_cents: rental.charge.amount_cents,
                   returned_at: rental.returned_at }, status:
  end
end
