module SetupRental
  def open_rental
    bike = Bike.create!(code: "T-7", daily_cents: 1800)
    rider = Rider.create!(name: "Jo")
    rental = Rental.create!(bike:, rider:, days: 2)
    Charge.create!(rental:, amount_cents: 3600)
    rental
  end
end
