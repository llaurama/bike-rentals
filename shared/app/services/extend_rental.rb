class ExtendRental < ApplicationService
  def initialize(rental:, days:)
    @rental = rental
    @days = days
  end

  def call
    @rental.with_lock do
      next failure(:already_returned) if @rental.returned_at
      next failure(:invalid_days) unless @days.is_a?(Integer) && @days.positive? && @rental.total_days + @days <= 14

      Extension.create!(rental: @rental, days: @days, amount_cents: @rental.bike.daily_cents * @days)
      RentalEvent.create!(rental: @rental, kind: "extension")
      success(@rental)
    end
  end
end
