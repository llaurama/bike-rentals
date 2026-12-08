class OpenShop < ActiveRecord::Migration[8.1]
  def change
    create_table :bikes do |t|
      t.string :code, null: false, index: { unique: true }
      t.integer :daily_cents, null: false
      t.check_constraint "daily_cents > 0"
    end
    create_table :riders do |t|
      t.string :name, null: false
    end
    create_table :rentals do |t|
      t.references :bike, null: false, foreign_key: true
      t.references :rider, null: false, foreign_key: true
      t.integer :days, null: false
      t.datetime :returned_at
      t.check_constraint "days BETWEEN 1 AND 14"
      t.index :bike_id, unique: true, where: "returned_at IS NULL", name: "one_open_rental"
    end
    create_table :charges do |t|
      t.references :rental, null: false, foreign_key: true, index: { unique: true }
      t.integer :amount_cents, null: false
      t.check_constraint "amount_cents > 0"
    end
  end
end
