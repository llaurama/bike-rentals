class AcceptReservations < ActiveRecord::Migration[8.1]
  def change
    create_table :reservations do |t|
      t.references :bike, foreign_key: true, null: false
      t.references :rider, foreign_key: true, null: false
      t.integer :days, null: false
      t.string :channel, null: false
      t.string :status, null: false
      t.check_constraint "days BETWEEN 1 AND 14"
      t.check_constraint "status IN ('confirmed', 'cancelled', 'pending')"
      t.check_constraint "channel IN ('online', 'partner', 'walk_in')"
    end
    add_reference :rentals, :reservation, foreign_key: true, index: { unique: true }

    create_table :extensions do |t|
      t.references :rental, foreign_key: true, null: false
      t.integer :days, null: false
      t.integer :amount_cents, null: false
      t.check_constraint "days > 0 AND amount_cents > 0"
    end
    create_table :cancellations do |t|
      t.references :reservation, foreign_key: true, null: false, index: { unique: true }
      t.datetime :cancelled_at, null: false
    end
    create_table :identity_checks do |t|
      t.references :rider, null: false, foreign_key: true, index: { unique: true }
      t.string :status, null: false
      t.check_constraint "status IN ('pending', 'verified', 'rejected')"
    end
  end
end
