class InsuranceRecordingTest < ActiveSupport::TestCase
  test "the synthetic insurer returns a policy reference for an eligible bike" do
    VCR.use_cassette("coverage", record: :none) do
      assert_equal "COVER-536", InsuranceClient.reference(Bike.new(code: "DOCK-5"))
    end
  end

  test "the synthetic insurer refuses bikes outside its service area" do
    VCR.use_cassette("coverage", record: :none) do
      assert_nil InsuranceClient.reference(Bike.new(code: "DENIED-6"))
    end
  end

  test "the vendor moved the reference inside coverage and checkout fails before writing" do
    location = Location.create!(name: "Pier Seven", insurance_required: true)
    bike = Bike.create!(code: "NEW-7", location:, daily_cents: 1200)
    rider = Rider.create!(name: "Nico")
    reservation = Reserve.call(bike:, rider:, days: 3).value
    VCR.use_cassette("coverage", record: :none) do
      assert_no_difference ["Rental.count", "Policy.count", "Charge.count", "Payment.count"] do
        error = assert_raises(KeyError) { FulfillReservation.call(reservation:) }
        assert_equal "reference", error.key
      end
    end
    assert bike.available?
    assert reservation.reload.confirmed?
  end
end
