abort "Use the test environment" unless Rails.env.test?
require "webmock"
require "sidekiq/testing"
require_relative "../shared/test/build_checkout"
require_relative "../shared/test/rental_rules"

WebMock.enable!
WebMock.disable_net_connect!
Sidekiq::Testing.fake!
include SetupRental

ActiveRecord::Schema.verbose = false
fixtures = {}
ApplicationRecord.transaction do
  connection = ApplicationRecord.connection
  schema = "checkout_#{SecureRandom.hex(8)}"
  connection.create_schema(schema)
  connection.schema_search_path = schema
  load Rails.root.join("db/schema.rb")

  rental = open_rental
  errors = RentalRules.violations(rental)
  abort "Invalid checkout: #{errors.join(', ')}" if errors.any?

  connection.tables.excluding("schema_migrations", "ar_internal_metadata").sort.each do |table|
    rows = connection.select_all("SELECT * FROM #{connection.quote_table_name(table)} ORDER BY id")
    next if rows.empty?

    entries = rows.to_h do |row|
      label = table == "rentals" && row.fetch("id") == rental.id ? "weekend" : "row_#{row.fetch('id')}"
      [label, row]
    end
    fixtures["#{table}.yml"] = YAML.dump(entries)
  end
  raise ActiveRecord::Rollback
end

directory = Rails.root.join("test/fixtures")
extra = directory.children.map(&:basename).map(&:to_s).grep(/\.yml\z/) - fixtures.keys
abort "Unexpected fixture files: #{extra.join(', ')}" if extra.any?
fixtures.each do |file, body|
  path = directory.join(file)
  if ENV["CHECK"]
    abort "Stale fixture: #{path.basename('.yml')}" unless path.file? && path.read == body
  else
    path.write(body)
  end
end
