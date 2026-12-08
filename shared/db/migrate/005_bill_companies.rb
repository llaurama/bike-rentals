class BillCompanies < ActiveRecord::Migration[8.1]
  def change
    create_table :corporate_accounts do |t|
      t.string :name, null: false
    end
    add_reference :riders, :corporate_account, foreign_key: true
    create_table :invoices do |t|
      t.references :corporate_account, null: false, foreign_key: true
      t.references :rental, null: false, foreign_key: true, index: { unique: true }
      t.integer :amount_cents, null: false
      t.string :status, null: false
      t.check_constraint "amount_cents > 0 AND status IN ('open', 'paid')"
    end
  end
end
