class InsureRentals < ActiveRecord::Migration[8.1]
  def change
    add_column :locations, :insurance_required, :boolean, default: false, null: false
    create_table :policies do |t|
      t.references :rental, null: false, foreign_key: true, index: { unique: true }
      t.string :reference, null: false
    end
    create_table :inspections do |t|
      t.references :rental, null: false, foreign_key: true, index: { unique: true }
      t.boolean :damaged, null: false
      t.integer :late_days, null: false
      t.check_constraint "late_days >= 0"
    end
    create_table :claims do |t|
      t.references :policy, null: false, foreign_key: true, index: { unique: true }
      t.string :status, null: false
      t.check_constraint "status IN ('pending', 'approved', 'rejected')"
    end
  end
end
