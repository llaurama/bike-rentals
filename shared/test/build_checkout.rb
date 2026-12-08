module SetupRental
  def open_rental
    location = Location.create!(name: "Harbor", insurance_required: true)
    bike = Bike.create!(code: "T-7", daily_cents: 1800, location:)
    rider = Rider.create!(name: "Jo")
    IdentityCheck.create!(rider:, status: "verified")
    booking = Reserve.call(bike:, rider:, days: 2, channel: "online")
    raise "Reservation failed: #{booking.code}" if booking.failure?

    coverage = WebMock.stub_request(:get, "https://insurance.example.test/coverage/T-7")
                      .to_return(status: 200, body: JSON.generate(reference: "POL-7"))
    checkout = FulfillReservation.call(reservation: booking.value)
    raise "Checkout failed: #{checkout.code}" if checkout.failure?

    checkout.value
  ensure
    WebMock.remove_request_stub(coverage) if coverage
  end
end
