require "tmpdir"
require "fileutils"
require_relative "../../ownership/loader"

abort "Use bin/fixture-trials" unless Rails.env.test? && [71, 72].include?(Integer(ENV.fetch("LAB_SLOT")))
ActiveRecord::Schema.verbose = false

def report(**values)
  puts JSON.generate(values)
end

def measure(**labels)
  count = 0
  callback = ->(*) { count += 1 }
  start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
  elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
  report(**labels, ms: (elapsed * 1000).round(2), sql_events: count)
end

def db
  ApplicationRecord.connection
end

def create_schema
  schema = "ownership_#{SecureRandom.hex(8)}"
  db.create_schema(schema)
  db.schema_search_path = schema
  load Rails.root.join("db/schema.rb")
  schema
end
