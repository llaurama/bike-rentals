require_relative "../../../service/test/test_helper"
require_relative "../pickup/inputs"
require_relative "../pickup/payload"
require_relative "../pickup/update"
require_relative "../pickup/controller"
require_relative "../pickup/test_records"
require_relative "outcome"
require_relative "callers"

class PickupResultTest < ActiveSupport::TestCase
  include PickupTestRecords
  ROUTES = ActionDispatch::Routing::RouteSet.new
  ROUTES.draw { post "/pickups", to: "result_pickups#create" }

  setup do
    prepare_pickup_records
    @http = ActionDispatch::Integration::Session.new(ROUTES)
  end

  def approve(**overrides)
    @http.post("/pickups", as: :json, params: { operation: "approve", reservation_id: @reservation.id,
                                                plan_id: @plan.id }.merge(overrides))
    @http.response.status
  end

  def scheduled(plan_id = @plan.id)
    ScheduledCollection.call(reservation_id: @reservation.id, plan_id:)
  end

  test "desk returns success only after booking" do
    assert_equal 204, approve
    assert_equal @reservation.reload.rental.id, @plan.reload.rental_id
  end

  test "desk reports rejection and keeps the original gear" do
    assert_equal 422, approve(extras: []), "desk must report rejection"
    assert_equal [@helmet.id, @rack.id], @plan.extras.order(:id).ids, "rejected edit must preserve gear"
    assert_nil @reservation.reload.rental
  end

  test "desk maps a missing plan and bad input to separate responses" do
    assert_equal 404, approve(plan_id: -1)
    assert_equal 400, approve(extras: nil)
    assert_nil @reservation.reload.rental
  end

  test "workflow receives the committed plan ID or a refusal code" do
    assert_equal :not_found, scheduled(-1)
    assert_equal @plan.id, scheduled
    assert_equal :rejected, scheduled, "repeat pickup must report rejection"
    assert_equal @reservation.reload.rental.id, @plan.reload.rental_id
  end

  test "unexpected upstream parse error propagates" do
    @reservation.bike.update!(location: Location.create!(name: "Harbor", insurance_required: true))
    stub_request(:get, "https://insurance.example.test/coverage/P-1").to_return(body: "{")
    assert_raises(JSON::ParserError) { scheduled }
    assert_nil @reservation.reload.rental
  end
end
