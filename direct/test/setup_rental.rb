module SetupRental
  def open_rental
    location = Location.create!(name: "Harbor", insurance_required: true)
    bike = Bike.create!(code: "T-7", daily_cents: 1800, location:)
    rider = Rider.create!(name: "Jo")
    IdentityCheck.create!(rider:, status: "verified")
    reservation = Reservation.create!(bike:, rider:, days: 2, channel: "online", status: "confirmed")
    rental = Rental.create!(bike:, rider:, days: 2, reservation:)
    Charge.create!(rental:, amount_cents: 3600)
    quote = Quote.create!(rental:, status: "finalized", total_cents: 3600)
    QuoteLine.create!(quote:, kind: "base", amount_cents: 3600)
    RentalEvent.create!(rental:, kind: "checkout")
    Policy.create!(rental:, reference: "POL-7")
    Payment.create!(rental:, provider: "legacy", status: "authorized", amount_cents: 3600)
    rental
  end
end
