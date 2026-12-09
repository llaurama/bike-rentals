require_relative "inventories"

db.schema_search_path = ENV.fetch("TRIAL_SCHEMA")
start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
FixtureInventory.new(Pathname(ENV.fetch("INVENTORY"))).load_plain
ready = Process.clock_gettime(Process::CLOCK_MONOTONIC)
ids = ENV.fetch("RENTAL_IDS").split(",").map { |id| Integer(id) }
exercise(ids)
report(slot: Integer(ENV.fetch("LAB_SLOT")), setup_ms: ((ready - start) * 1000).round(2),
       ready_ms: ((ready - Float(ENV.fetch("STARTED"))) * 1000).round(2))
