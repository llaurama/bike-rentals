require "tmpdir"
require_relative "loader"
require_relative "../test/rental_rules"

abort "Use bin/ownership" unless Rails.env.test? && ApplicationRecord.connection.current_database == "bikes_generated_test_61"
ActiveRecord::Schema.verbose = false

def check(condition, message)
  raise message unless condition
  puts "  PASS  #{message}"
end

def probe
  db = ApplicationRecord.connection
  schema = "ownership_#{SecureRandom.hex(8)}"
  db.create_schema(schema)
  begin
    db.schema_search_path = schema
    load Rails.root.join("db/schema.rb")
    yield db
  ensure
    db.schema_search_path = "public"
    db.drop_schema(schema, force: :cascade)
  end
end

def expect_error(type)
  yield
  raise "Expected #{type}"
rescue type => error
  error
end

def snapshot(db)
  db.tables.excluding("schema_migrations", "ar_internal_metadata").sort.to_h do |table|
    [table, db.select_rows("SELECT * FROM #{db.quote_table_name(table)} ORDER BY 1, 2")]
  end
end

def run_cases(a, b, broken, extra)
  probe do |db|
    FixtureInventory.new(a).load_plain
    before = snapshot(db)
    expect_error(FixtureInventory::Conflict) { FixtureInventory.new(b).load_tracked }
    check(before == snapshot(db), "First tracked load refuses to adopt existing rows")
    FixtureInventory.new(b).load_plain
    check(!Bike.sole.insured_site? && Rental.sole.policy&.reference == "POL-7", "Plain Rails leaves the old policy")
  end

  probe do |db|
    FixtureInventory.new(extra).load_plain
    other = CorporateAccount.create!(name: "Independent")
    db.execute("DELETE FROM corporate_accounts")
    FixtureInventory.new(a).load_plain
    check(!CorporateAccount.exists?(other.id), "Whole-table cleanup loses the independent account")
  end

  probe do |db|
    FixtureInventory.new(a).load_tracked
    pid = db.raw_connection.backend_pid
    schema = db.schema_search_path
    db.reconnect!
    db.schema_search_path = schema
    reconnected = pid != db.raw_connection.backend_pid && db.current_schema == schema
    check(reconnected && Policy.sole.reference == "POL-7", "A new database session sees the same policy")
    before = snapshot(db)
    error = expect_error(ActiveRecord::StatementInvalid) { FixtureInventory.new(broken).load_tracked }
    check(error.cause.is_a?(PG::CheckViolation) && before == snapshot(db), "A failed bike insert restores the policy and leaves history intact")
    db.execute("ALTER TABLE fixture_rows ADD CONSTRAINT reject_riders CHECK (source <> 'riders') NOT VALID")
    error = expect_error(ActiveRecord::StatementInvalid) { FixtureInventory.new(b).load_tracked }
    constraint = error.cause.result.error_field(PG::Result::PG_DIAG_CONSTRAINT_NAME)
    check(constraint == "reject_riders" && before == snapshot(db), "Failed history rewrite restores rows and previous history")
    db.execute("ALTER TABLE fixture_rows DROP CONSTRAINT reject_riders")
    claim = Claim.create!(policy: Policy.sole, status: "pending")
    before = snapshot(db)
    expect_error(ActiveRecord::InvalidForeignKey) { FixtureInventory.new(b).load_tracked }
    check(before == snapshot(db), "A live claim blocks policy removal without data loss")
    claim.destroy!
    %w[Switch Reload].each do |action|
      FixtureInventory.new(b).load_tracked
      valid = !Bike.sole.insured_site? && Policy.none? && RentalRules.violations(Rental.sole).empty?
      check(valid, "#{action} to uninsured checkout leaves no policy")
    end
    FixtureInventory.new(a).load_tracked
    insured = Bike.sole.insured_site? && Rental.sole.policy&.reference == "POL-7"
    check(insured && RentalRules.violations(Rental.sole).empty?, "Switching back restores insurance")
    attributes = Policy.sole.attributes
    Policy.delete_all
    Policy.create!(attributes)
    expect_error(FixtureInventory::Conflict) { FixtureInventory.new(b).load_tracked }
    check(Policy.sole.attributes == attributes, "An identical replacement with the same ID survives")
  end

  probe do |db|
    FixtureInventory.new(extra).load_tracked
    other = CorporateAccount.create!(name: "Independent")
    before = snapshot(db)
    expect_error(FixtureInventory::Conflict) { FixtureInventory.new(extra).load_tracked }
    check(before == snapshot(db), "A mixed active table blocks Rails replacement")
    FixtureInventory.new(a).load_tracked
    check(CorporateAccount.sole.attributes == other.attributes, "Retiring the account fixture preserves the independent account")
    expect_error(FixtureInventory::Conflict) { FixtureInventory.new(extra).load_tracked }
    check(CorporateAccount.sole.attributes == other.attributes, "Returning fixtures cannot overwrite the independent account")
  end
end

%w[generated manual].each do |app|
  puts app
  Dir.mktmpdir do |root|
    a = Rails.root.parent.join(app, "test/fixtures")
    b, broken, extra = %w[uninsured broken extra].map { |name| Pathname(root).join(name) }
    FileUtils.cp_r(a, b)
    b.join("policies.yml").delete
    location = b.join("locations.yml")
    location.write(location.read.sub("insurance_required: true", "insurance_required: false"))
    FileUtils.cp_r(b, broken)
    bike = broken.join("bikes.yml")
    bike.write(bike.read.sub("daily_cents: 1800", "daily_cents: -1"))
    FileUtils.cp_r(a, extra)
    extra.join("corporate_accounts.yml").write("hotel:\n  id: 42\n  name: Hotel\n")
    ApplicationRecord.uncached { run_cases(a, b, broken, extra) }
  end
end
