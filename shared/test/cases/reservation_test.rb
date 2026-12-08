class ReservationTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  setup do
    @bike = Bike.create!(code: "R-5", daily_cents: 2000)
    @rider = Rider.create!(name: "Ivy")
  end

  def inputs(channel)
    params = { bike: @bike, rider: @rider, channel: }
    if channel == "partner"
      params.merge!(partner: Partner.create!(name: "Travel desk"), external_id: "ABC")
    end
    params
  end

  %w[online walk_in partner].each do |channel|
    [nil, "verified", "pending", "rejected"].product([1, 7, 14]).each do |identity, days|
      test "#{channel} booking for #{days} days with #{identity || 'no'} verification" do
        @rider.create_identity_check!(status: identity) if identity
        params = inputs(channel)
        result = Reserve.call(**params, days:)
        if identity == "rejected"
          assert_equal :rejected, result.code
          assert_empty @rider.reservations
        else
          reservation = result.value.reload
          assert_equal [@rider, @bike, days, channel], [reservation.rider, reservation.bike, reservation.days, reservation.channel]
          assert_equal identity == "pending" ? "pending" : "confirmed", reservation.status
          if channel == "partner"
            assert_equal "ABC", reservation.partner_booking.external_id
            assert_equal params.fetch(:partner), reservation.partner_booking.partner
          else
            assert_nil reservation.partner_booking
          end
          assert @bike.available?
        end
      end
    end

    [nil, -1, 0, 15, 1.25, "3"].each do |days|
      test "#{channel} refuses a duration of #{days.inspect}" do
        assert_no_difference ["Reservation.count", "PartnerBooking.count"] do
          assert_equal :invalid_days, Reserve.call(**inputs(channel), days:).code
        end
      end
    end

    test "#{channel} refuses an occupied bike" do
      bike = open_rental.bike
      assert_equal :unavailable, Reserve.call(**inputs(channel).merge(bike:), days: 1).code
      assert_empty @rider.reservations
    end

    %w[confirmed pending].each do |status|
      test "cancel a #{status} #{channel} booking before collection once" do
        @rider.create_identity_check!(status: "pending") if status == "pending"
        reservation = Reserve.call(**inputs(channel), days: 2).value
        assert CancelReservation.call(reservation:).success?
        assert_equal "cancelled", reservation.reload.status
        refute reservation.confirmed?
        assert_equal :already_cancelled, CancelReservation.call(reservation:).code
        assert_equal 1, Cancellation.where(reservation:).count
        assert_equal :not_confirmed, FulfillReservation.call(reservation:).code
        assert @bike.available?
      end
    end
  end

  [nil, "", "unknown", "PARTNER", :online].each do |channel|
    test "invalid source #{channel.inspect} creates no booking" do
      assert_equal :invalid_channel, Reserve.call(bike: @bike, rider: @rider, channel:, days: 1).code
      assert_empty @rider.reservations
    end
  end

  [nil, "", " "].each do |external_id|
    test "partner requires an external reference instead of #{external_id.inspect}" do
      params = inputs("partner").merge(external_id:)
      assert_equal :missing_partner, Reserve.call(**params, days: 1).code
      assert_empty @rider.reservations
    end
  end

  test "partner reference must identify a partner" do
    params = inputs("partner").except(:partner)
    assert_equal :missing_partner, Reserve.call(**params, days: 1).code
  end

  test "duplicate reference across two partners is allowed" do
    first = Reserve.call(**inputs("partner"), days: 1).value
    second = Reserve.call(**inputs("partner"), days: 1).value
    refute_equal first.id, second.id
    assert_equal 2, @rider.reservations.count
  end

  test "retry within the same partner cannot replace original terms" do
    params = inputs("partner")
    first = Reserve.call(**params, days: 1).value
    assert_equal :duplicate, Reserve.call(**params, days: 2).code
    assert_equal [first.id], @rider.reservations.pluck(:id)
    assert_equal 1, first.reload.days
  end
end
