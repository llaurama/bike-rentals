class ReceiptPresenter
  def initialize(rental)
    @rental = rental
  end

  def as_json(_options = nil)
    rental = @rental
    { id: rental.id, bike: rental.bike.code, rider: rental.rider.name,
      days: rental.days, amount_cents: rental.charge.amount_cents,
      returned_at: rental.returned_at }
  end
end
