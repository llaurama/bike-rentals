require_relative "../../../service/test/test_helper"
require_relative "inputs"
require_relative "payload"
require_relative "update"
require_relative "controller"
require_relative "workflow"

class PickupCheckoutTest < ActiveSupport::TestCase
  ROUTES = ActionDispatch::Routing::RouteSet.new
  ROUTES.draw { post "/pickups", to: "pickup#create" }

  setup do
    db = ApplicationRecord.connection
    raise "Use bin/pickup-trial" unless Rails.env.test? && db.current_database == "bikes_service_test_81"
    db.create_table(:pickup_plans) do |t|
      t.references :reservation, null: false, foreign_key: true
      t.boolean :trail, null: false
      t.references :rental, foreign_key: true, index: { unique: true }
    end
    db.create_table(:pickup_extras) do |t|
      t.references :plan, null: false, foreign_key: { to_table: :pickup_plans }
      t.string :kind, null: false
      t.integer :quantity, null: false
    end
    bike = Bike.create!(code: "P-1", daily_cents: 1800)
    @reservation = Reserve.call(bike:, rider: Rider.create!(name: "Jo"), days: 2).value
    @plan = Pickup::Plan.create!(reservation_id: @reservation.id, trail: true)
    @alternative = Pickup::Plan.create!(reservation_id: @reservation.id, trail: false)
    @helmet = @plan.extras.create!(kind: "helmet", quantity: 1)
    @rack = @plan.extras.create!(kind: "rack", quantity: 1)
    @session = ActionDispatch::Integration::Session.new(ROUTES)
  end

  def post_pickup(operation, **fields)
    @session.post("/pickups", params: { reservation_id: @reservation.id, plan_id: @plan.id,
                                        operation: }.merge(fields), as: :json)
    @session.response.status
  end

  def automatic(plan_id = @plan.id)
    Pickup::ScheduledPickup.call(reservation_id: @reservation.id, plan_id:)
  end

  test "workflow preserves extras and collects exactly one of two plans" do
    automatic
    rental = @reservation.reload.rental
    assert_equal rental.id, @plan.reload.rental_id
    assert_nil @alternative.reload.rental_id
    assert_equal [@helmet.id, @rack.id], @plan.extras.order(:id).ids
    assert_equal 3600, rental.charge.amount_cents
    assert_equal "authorized", rental.payment.status
    assert_raises(Pickup::Rejected) { automatic(@alternative.id) }
    assert_nil @alternative.reload.rental_id
  end

  test "automatic city pickup keeps optional gear even when approval allows no gear" do
    basket = @alternative.extras.create!(kind: "basket", quantity: 1)
    automatic(@alternative.id)
    assert_equal @reservation.reload.rental.id, @alternative.reload.rental_id
    assert_equal [basket.id], @alternative.extras.order(:id).ids, "automatic gear must survive"
    assert_nil @plan.reload.rental_id
  end

  test "duplicate IDs and nonpositive quantities reject the replacement" do
    item = { id: @helmet.id, kind: "helmet", quantity: 1 }
    [[item, item], [item.merge(quantity: 0)]].each do |rows|
      assert_equal 422, post_pickup("save", extras: rows)
      assert_equal [@helmet.id, @rack.id], @plan.extras.order(:id).ids
    end
  end

  test "controller saves an entire replacement before later approval" do
    assert_equal 204, post_pickup("save", extras: [{ id: @helmet.id, kind: "helmet", quantity: 2 },
                                                  { kind: "light", quantity: 1 }])
    assert_equal 2, @helmet.reload.quantity
    assert_equal %w[helmet light], @plan.extras.order(:kind).pluck(:kind)
    assert_nil @reservation.reload.rental
    assert_equal 204, post_pickup("approve")
    assert_equal 2, @helmet.reload.quantity
    assert_equal @reservation.reload.rental.id, @plan.reload.rental_id
  end

  test "omitting extras keeps them while an empty replacement clears them" do
    assert_equal 204, post_pickup("save")
    assert_equal 2, @plan.extras.count
    assert_equal 204, post_pickup("save", extras: [])
    assert_empty @plan.extras.reload
    assert_raises(Pickup::Rejected) { automatic }
    assert_nil @reservation.reload.rental
  end

  test "approval validates post-edit gear and rolls the entire replacement back" do
    assert_equal 422, post_pickup("approve", extras: [{ kind: "light", quantity: 1 }]), "post-edit helmet rule"
    assert_equal [@helmet.id, @rack.id], @plan.extras.order(:id).ids
    assert_nil @reservation.reload.rental
    assert_nil @plan.reload.rental_id
  end

  test "a typed integer can identify another reservation's plan" do
    other = Reserve.call(bike: Bike.create!(code: "P-2", daily_cents: 1000),
                         rider: @reservation.rider, days: 1).value
    foreign = Pickup::Plan.create!(reservation_id: other.id, trail: false)
    assert_raises(ActiveRecord::RecordNotFound, "foreign plan must be refused") { automatic(foreign.id) }
    assert_nil foreign.reload.rental_id
    assert_nil @reservation.reload.rental
  end

  test "a replacement cannot edit an extra from another plan" do
    foreign = @alternative.extras.create!(kind: "basket", quantity: 1)
    assert_equal 404, post_pickup("save", extras: [{ id: @helmet.id, kind: "helmet", quantity: 2 },
                                                  { id: foreign.id, kind: "basket", quantity: 3 }])
    assert_equal 1, @helmet.reload.quantity
    assert_equal 1, foreign.reload.quantity
    assert_equal 2, @plan.extras.count
  end

  test "a downstream rejection rolls back valid gear edits" do
    @reservation.update!(status: "pending")
    assert_equal 422, post_pickup("approve", extras: [{ id: @helmet.id, kind: "helmet", quantity: 2 }])
    assert_equal 1, @helmet.reload.quantity, "gear update must roll back"
    assert @plan.extras.exists?(@rack.id)
    assert_nil @reservation.reload.rental
  end

  test "malformed upstream JSON is distinct from a bad request body" do
    @reservation.bike.update!(location: Location.create!(name: "Insured", insurance_required: true))
    stub_request(:get, "https://insurance.example.test/coverage/P-1").to_return(body: "{")
    assert_raises(JSON::ParserError) { post_pickup("approve") }
    assert_nil @reservation.reload.rental
  end

  test "runtime parsing rejects malformed JSON field values before mutation" do
    [{ extras: nil }, { extras: {} }, { plan_id: @plan.id.to_s }, { extras: [{ kind: "rack", quantity: "1" }] }].each do |fields|
      assert_equal 400, post_pickup("approve", **fields)
    end
    assert_equal 2, @plan.extras.count
    assert_nil @reservation.reload.rental
  end
end
