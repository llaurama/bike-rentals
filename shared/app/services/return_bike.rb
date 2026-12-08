class ReturnBike < ApplicationService
  def initialize(rental:)
    @rental = rental
  end

  def call
    open_rental = Rental.where(id: @rental.id, returned_at: nil)
    if open_rental.update_all(returned_at: Time.current).zero?
      failure(:already_returned, "This bike was already returned.")
    else
      success(@rental.reload)
    end
  end
end
