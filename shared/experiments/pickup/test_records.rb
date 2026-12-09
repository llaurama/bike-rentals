module PickupTestRecords
  def prepare_pickup_records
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
  end
end
