class OnboardPartners < ActiveRecord::Migration[8.1]
  def change
    create_table :partners do |t|
      t.string :name, null: false
    end
    create_table :partner_bookings do |t|
      t.references :partner, null: false, foreign_key: true
      t.references :reservation, null: false, foreign_key: true, index: { unique: true }
      t.string :external_id, null: false
      t.index [:partner_id, :external_id], unique: true
    end
  end
end
