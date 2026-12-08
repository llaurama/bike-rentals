module SetupRental
  def open_rental
    bike = Bike.create!(code: "T-7", daily_cents: 1800)
    rider = Rider.create!(name: "Jo")
    result = Checkout.call(bike:, rider:, days: 2)
    raise result.errors.join(", ") if result.failure?

    result.value
  end
end
