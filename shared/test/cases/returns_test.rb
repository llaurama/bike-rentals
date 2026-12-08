class ReturnsTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  [0, 1, 3, 14].product([true, false], [0, 1, 7]).each do |late_days, damaged, extension|
    test "#{late_days} days late with damage #{damaged} after #{extension} extra days" do
      rental = open_rental
      policy_id = rental.policy&.id
      if extension.positive?
        assert ExtendRental.call(rental:, days: extension).success?
      end
      assert ReturnBike.call(rental:, late_days:, damaged:).success?
      assert rental.reload.bike.available?
      assert_equal [late_days, damaged], [rental.inspection.late_days, rental.inspection.damaged]
      assert_equal 1800 * (extension + late_days), rental.outstanding_fees_cents
      if late_days.zero?
        assert_nil rental.late_fee
      else
        assert_equal late_days * 1800, rental.late_fee.amount_cents
      end
      assert_equal policy_id, rental.policy&.id if policy_id
      if damaged && policy_id
        assert_equal "pending", Claim.find_by!(policy_id:).status
      else
        assert_empty Claim.joins(:policy).where(policies: { rental_id: rental.id })
      end
      assert_equal :already_returned, ReturnBike.call(rental:, late_days:, damaged:).code
      assert_equal 1, rental.rental_events.where(kind: "return").count
    end
  end

  [[nil, false], [-1, false], ["2", false], [1.5, true], [0, nil], [1, "no"], [1, 1], [1, 0]].each do |late_days, damaged|
    test "reject invalid inspection #{late_days.inspect} late and #{damaged.inspect} damage" do
      rental = open_rental
      assert_equal :invalid_return, ReturnBike.call(rental:, late_days:, damaged:).code
      assert_nil rental.reload.inspection
      refute rental.bike.available?
    end
  end
end
