module SetupRental
  def open_rental
    rental = rentals(:weekend)
    Charge.create!(rental:, amount_cents: 3600)
    rental
  end
end
