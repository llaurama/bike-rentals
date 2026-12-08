class BookingApiTest < ActionDispatch::IntegrationTest
  setup do
    @bike = Bike.create!(code: "H-5", daily_cents: 1500)
    @rider = Rider.create!(name: "Lou")
  end

  %w[online partner walk_in].product([1, 14], %w[verified pending], %w[cancel collect]).each do |channel, days, identity, action|
    test "#{action} a #{days} day #{channel} booking with #{identity} identity" do
      @rider.create_identity_check!(status: identity)
      inputs = { bike_id: @bike.id, rider_id: @rider.id, days:, channel: }
      if channel == "partner"
        inputs.merge!(partner_id: Partner.create!(name: "Inn").id, external_id: "hotel-5")
      end
      post "/reservations", params: inputs, as: :json
      assert_response :created
      id = response.parsed_body.fetch("id")
      post "/reservations/#{id}/#{action}"
      if action == "cancel"
        assert_response :ok
        assert_equal "cancelled", response.parsed_body["status"]
        assert Reservation.find(id).cancellation
        assert @bike.available?
        post "/reservations/#{id}/cancel"
        assert_response :conflict
      elsif identity == "pending"
        assert_response 422
        assert_equal "not_confirmed", response.parsed_body["error"]
        assert_empty @bike.rentals
      else
        assert_response :created
        assert_equal 1500 * days, response.parsed_body.fetch("amount_cents")
        assert_empty RentalRules.violations(@bike.rentals.sole)
        post "/reservations/#{id}/cancel"
        assert_response :conflict
      end
    end
  end
end
