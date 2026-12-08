class ExpandLocations < ActiveRecord::Migration[8.1]
  def change
    create_table :locations do |t|
      t.string :name, null: false, index: { unique: true }
    end
    add_reference :bikes, :location, foreign_key: true
    reversible do |dir|
      dir.up do
        execute "INSERT INTO locations (name) SELECT 'Original' WHERE EXISTS (SELECT 1 FROM bikes)"
        execute "UPDATE bikes SET location_id = (SELECT id FROM locations WHERE name = 'Original')"
      end
    end
    create_table :exchanges do |t|
      t.references :rental, null: false, foreign_key: true
      t.references :previous_bike, null: false, foreign_key: { to_table: :bikes }
      t.references :replacement_bike, null: false, foreign_key: { to_table: :bikes }
      t.check_constraint "previous_bike_id <> replacement_bike_id"
    end
  end
end
