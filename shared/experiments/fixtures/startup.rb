require "open3"
require_relative "inventories"

config = ActiveRecord::Base.connection_db_config.configuration_hash
slots = [71, 72]
connect = ->(slot) { ActiveRecord::Base.establish_connection(config.merge(database: "bikes_generated_test_#{slot}")) }
schemas = {}
begin
  slots.each do |slot|
    connect.call(slot)
    schemas[slot] = create_schema
  end
  Dir.mktmpdir do |tmp|
    root = Pathname(tmp)
    full = inventory(root.join("all"), 1..100)
    groups = { 71 => [1, 2], 72 => [2, 3] }
    selections = groups.to_h { |slot, ids| [slot, inventory(root.join("group_#{slot}"), ids)] }
    3.times do |round|
      [1, 2].rotate(round).each do |workers|
        [:full, :subset].rotate(round).each do |mode|
          reports = slots.take(workers).map do |slot|
            Thread.new do
              env = { "LAB_SLOT" => slot.to_s, "TRIAL_SCHEMA" => schemas.fetch(slot),
                      "INVENTORY" => (mode == :full ? full : selections.fetch(slot)).to_s,
                      "RENTAL_IDS" => groups.fetch(slot).join(","),
                      "STARTED" => Process.clock_gettime(Process::CLOCK_MONOTONIC).to_s }
              output, error, status = Open3.capture3(env, "bin/rails", "runner", File.join(__dir__, "worker.rb"))
              raise error + output unless status.success?
              JSON.parse(output)
            end
          end
          reports.map(&:value).each do |worker|
            report(experiment: :startup, round: round + 1, workers:, mode:, **worker.symbolize_keys)
          end
        end
      end
    end
  end
ensure
  schemas.each do |slot, schema|
    connect.call(slot)
    db.schema_search_path = "public"
    db.drop_schema(schema, force: :cascade)
  end
end
