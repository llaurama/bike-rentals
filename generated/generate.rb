abort "Use the test environment" unless Rails.env.test?
ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
ActiveRecord::Schema.verbose = false
load Rails.root.join("db/schema.rb")
require_relative "../shared/test/build_checkout"
include SetupRental

Rental.transaction(requires_new: true) do
  rental = open_rental
  raise "Unexpected checkout" unless rental.reload.charge.amount_cents == 3600 && !rental.bike.available?

  rows = {
    bikes: { touring: rental.bike },
    riders: { jo: rental.rider },
    rentals: { weekend: rental },
    charges: { weekend: rental.charge }
  }
  rows.each do |table, entries|
    data = entries.to_h { |label, row| [label.to_s, row.attributes] }
    path = Rails.root.join("test/fixtures", "#{table}.yml")
    body = YAML.dump(data)
    if ENV["CHECK"]
      abort "Stale fixture: #{table}" unless path.read == body
    else
      path.write(body)
    end
  end
  raise ActiveRecord::Rollback
end
