class ItemizePrices < ActiveRecord::Migration[8.1]
  def change
    create_table :quotes do |t|
      t.references :rental, null: false, foreign_key: true, index: { unique: true }
      t.string :status, null: false
      t.integer :total_cents, null: false
      t.check_constraint "total_cents > 0 AND status IN ('draft', 'finalized')"
    end
    create_table :quote_lines do |t|
      t.references :quote, null: false, foreign_key: true
      t.string :kind, null: false
      t.integer :amount_cents, null: false
      t.index [:quote_id, :kind], unique: true
    end
    create_table :rental_events do |t|
      t.references :rental, null: false, foreign_key: true
      t.string :kind, null: false
    end
    create_table :late_fees do |t|
      t.references :rental, null: false, foreign_key: true, index: { unique: true }
      t.integer :amount_cents, null: false
      t.check_constraint "amount_cents > 0"
    end
    create_table :memberships do |t|
      t.references :rider, null: false, foreign_key: true, index: { unique: true }
      t.integer :discount_percent, null: false
      t.check_constraint "discount_percent BETWEEN 1 AND 50"
    end
  end
end
