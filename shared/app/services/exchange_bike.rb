class ExchangeBike < ApplicationService
  def initialize(rental:, bike:)
    @rental = rental
    @bike = bike
  end

  def call
    @rental.with_lock(requires_new: true) do
      next failure(:already_returned) if @rental.returned_at
      next failure(:wrong_location) unless @bike.location_id == @rental.bike.location_id
      next failure(:unavailable) unless @bike.available?

      previous_bike = @rental.bike
      @rental.update!(bike: @bike)
      Exchange.create!(rental: @rental, previous_bike:, replacement_bike: @bike)
      RentalEvent.create!(rental: @rental, kind: "exchange")
      success(@rental)
    end
  rescue ActiveRecord::RecordNotUnique
    raise if @bike.available?

    failure(:unavailable)
  end
end
