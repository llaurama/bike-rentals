class SettlePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :payments do |t|
      t.references :rental, null: false, foreign_key: true, index: { unique: true }
      t.string :provider, null: false
      t.string :status, null: false
      t.integer :amount_cents, null: false
      t.check_constraint "amount_cents > 0 AND provider IN ('legacy', 'modern')"
      t.check_constraint "status IN ('authorized', 'captured', 'refunded', 'failed')"
    end
    create_table :refunds do |t|
      t.references :payment, null: false, foreign_key: true
      t.integer :amount_cents, null: false
      t.check_constraint "amount_cents > 0"
    end
    create_table :payment_attempts do |t|
      t.references :payment, null: false, foreign_key: true
      t.string :reference, null: false, index: { unique: true }
    end
  end
end
