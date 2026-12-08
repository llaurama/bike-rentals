class Checkout < ApplicationService
  def initialize(bike:, rider:, days:)
    @bike = bike
    @rider = rider
    @days = days
  end

  def call
    unless @days.is_a?(Integer) && @days.between?(1, 14)
      return failure(:invalid_days, "Choose 1 to 14 whole days.")
    end

    rental = nil
    Rental.transaction(requires_new: true) do
      rental = Rental.create!(bike: @bike, rider: @rider, days: @days)
      Charge.create!(rental:, amount_cents: @bike.daily_cents * @days)
    end
    success(rental)
  rescue ActiveRecord::RecordNotUnique
    raise if rental

    failure(:unavailable, "This bike is already out.")
  end
end
