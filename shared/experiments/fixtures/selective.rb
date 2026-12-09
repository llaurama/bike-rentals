require_relative "inventories"

Dir.mktmpdir do |tmp|
  root = Pathname(tmp)
  full = inventory(root.join("all"), 1..100)
  files = [[1, 2], [2, 3]].to_h { |ids| [ids, inventory(root.join("file_#{ids.first}"), ids)] }
  3.times do |round|
    [:full, :subset].rotate(round).each do |mode|
      schema = create_schema
      begin
        files.each_with_index do |(ids, selected), worker|
          measure(experiment: :selective, mode:, round: round + 1, file: worker + 1) do
            FixtureInventory.new(mode == :full ? full : selected).load_plain
          end
          exercise(ids)
          expected = mode == :full ? (1..100).to_a : ids
          raise "Wrong checkout inventory" unless Rental.order(:id).ids == expected
        end
        if mode == :subset
          raise "Expected a destructive switch" if Rental.exists?(1)
          # Restore one file's rows after a temporary load by rolling it back.
          db.transaction do
            FixtureInventory.new(files.values.first).load_plain
            exercise([1, 2])
            raise ActiveRecord::Rollback
          end
          exercise([2, 3])
          raise "Wrong inventory after rollback" unless Rental.order(:id).ids == [2, 3]
        end
      ensure
        db.schema_search_path = "public"
        db.drop_schema(schema, force: :cascade)
      end
    end
  end
end
