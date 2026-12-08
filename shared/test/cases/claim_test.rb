class ClaimTest < ActiveSupport::TestCase
  setup do
    bike = Bike.create!(code: "Damaged", daily_cents: 2300)
    rider = Rider.create!(name: "Val")
    @rental = Checkout.call(bike:, rider:, days: 3).value
    @rental.create_policy!(reference: "P-09")
    ReturnBike.call(rental: @rental, damaged: true)
    @claim = @rental.reload.policy.claim
  end

  [nil, true, "", "pending", "review"].each do |decision|
    test "reject an unsupported claim decision #{decision.inspect}" do
      assert_no_difference "RentalEvent.count" do
        assert_equal :invalid_decision, ResolveClaim.call(claim: @claim, decision:).code
      end
      assert_equal "pending", @claim.reload.status
    end
  end

  %w[approved rejected].product(%w[approved rejected], [true, false], [0, 1, 7]).each do |first, second, stale, days|
    test "#{first} then #{second} after #{days} days with stale object #{stale}" do
      original = Claim.find(@claim.id)
      assert ResolveClaim.call(claim: @claim, decision: first).success?
      travel days.days do
        attempt = ResolveClaim.call(claim: stale ? original : @claim, decision: second)
        assert_equal :already_resolved, attempt.code
        assert_equal first, @claim.reload.status
        assert_equal ["claim_#{first}"], @rental.rental_events.where("kind LIKE 'claim_%'").pluck(:kind)
      end
    end
  end
end
