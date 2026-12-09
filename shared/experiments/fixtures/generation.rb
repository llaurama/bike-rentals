require_relative "support"
require "active_support/testing/time_helpers"
require "digest"
require "json_schemer"
require "webmock"
require "sidekiq/testing"
require "stringio"
require_relative "../../maintenance/second_checkout"
require_relative "../../test/rental_rules"

include ActiveSupport::Testing::TimeHelpers
WebMock.enable!
WebMock.disable_net_connect!
Sidekiq::Testing.fake!

# Use the real exporter and recipe in a temporary copy. Only replacement sites
# below vary. Refuse to run if an edit no longer has exactly one target.
def replace_once(source, old, replacement)
  raise "Changed trial input: #{old}" unless source.scan(old).size == 1
  source.sub(old) { replacement }
end

def contents(dir)
  dir.glob("*.yml").to_h { |file| [file.basename.to_s, file.binread] }
end

def digest(files)
  Digest::SHA256.hexdigest(files.sort.flatten.join("\0"))
end

# A proposed $3 insurance handling fee. Both checkout scenarios run this
# pricing method, but only insured bookings qualify for the fee.
module TrialPricing
  private

  def price(rental)
    base = super
    return base unless Thread.current[:trial_fee] && rental.bike.insured_site?

    rental.quote.quote_lines.create!(kind: "insurance_fee", amount_cents: 300)
    rental.quote.update!(total_cents: base + 300)
    base + 300
  end
end
FulfillReservation.prepend(TrialPricing)

def export(root, scenario, fee:, check: false)
  Thread.current[:trial_fee] = fee
  original = Rails.root.join("generate.rb")
  source = original.read
  source = replace_once(source, 'Rails.root.join("test/fixtures")', "Pathname(#{root.join(scenario).to_s.dump})")
  source = replace_once(source, "  rental = open_rental", "  rental = office_rental") if scenario == "office"
  recipe = Rails.root.parent.join("shared/test/build_checkout.rb").read
  recipe = replace_once(recipe, 'JSON.generate(reference: "POL-7")', "File.read(#{File.join(__dir__, 'approval.json').dump})")
  # The temporary module shadows the original recipe for this runner only.
  eval(recipe, TOPLEVEL_BINDING, "fixture_trial_recipe.rb")
  source = replace_once(source, 'require_relative "../shared/test/build_checkout"', '# Trial recipe loaded above.')
  previous = ENV["CHECK"]
  check ? ENV["CHECK"] = "1" : ENV.delete("CHECK")
  eval(source, TOPLEVEL_BINDING, original.to_s)
ensure
  db.schema_search_path = "public"
  Thread.current[:trial_fee] = false
  ENV["CHECK"] = previous
end

def expected_failure(root, pattern, scenario: "weekend")
  captured = StringIO.new
  saved = $stderr
  $stderr = captured
  begin
    export(root, scenario, fee: true, check: true)
  rescue SystemExit => e
    raise unless !e.success? && captured.string.match?(pattern)
  else
    raise "Expected freshness failure"
  ensure
    $stderr = saved
  end
end

spec = YAML.safe_load_file(File.join(__dir__, "../insurance/openapi.yml"))
schema = spec.fetch("paths").fetch("/coverage/{code}").fetch("get").fetch("responses")
             .fetch("200").fetch("content").fetch("application/json").fetch("schema")
approval = File.binread(File.join(__dir__, "approval.json"))
raise "Invalid response fixture" unless JSONSchemer.schema(schema).valid?(JSON.parse(approval))
verified = 0
WebMock.after_request do |request, response|
  raise "Wrong HTTP interaction" unless request.method == :get && request.uri.to_s.end_with?("/coverage/T-7") &&
                                         response.status.first == 200 && response.body == approval
  verified += 1
end

config = ActiveRecord::Base.connection_db_config.configuration_hash
Dir.mktmpdir do |tmp|
  root = Pathname(tmp)
  %w[weekend office].each { |sub| root.join(sub).mkdir }
  before = contents(Rails.root.join("test/fixtures"))
  admin = PG.connect(host: ENV.fetch("PGHOST"), user: ENV.fetch("PGUSER"), dbname: "postgres")
  files_by_database = [71, 72].map do |seed|
    name = "bikes_fixture_trial_#{SecureRandom.hex(8)}"
    admin.exec("CREATE DATABASE #{name}")
    begin
      ActiveRecord::Base.establish_connection(config.merge(database: name))
      create_schema
      db.execute("ALTER SEQUENCE riders_id_seq RESTART WITH #{seed * 100}")
      raise "Wrong sequence" unless Rider.create!(name: "Seed").id == seed * 100
      srand(seed)
      travel_to(Time.utc(2026 + seed - 71, 1, 1)) do
        export(root, "weekend", fee: false)
        raise "Unstable committed fixtures" unless contents(root.join("weekend")) == before
      end
      digest(contents(root.join("weekend")))
    ensure
      ActiveRecord::Base.connection_pool.disconnect!
      admin.exec("DROP DATABASE #{name}")
      ActiveRecord::Base.establish_connection(config)
    end
  end
  admin.close
  raise "Unstable file set" unless files_by_database.uniq.one?
  expected_failure(root, /Stale fixture/)
  export(root, "weekend", fee: true)
  revised = contents(root.join("weekend"))
  changed = before.keys.select { |key| before[key] != revised[key] }.sort
  raise "Unexpected output" unless changed == %w[charges.yml payments.yml quote_lines.yml quotes.yml]
  snapshot = File.join(__dir__, "../../../results/fixture-trials/revised.yml")
  actual = changed.to_h { |key| [key, YAML.safe_load(revised.fetch(key))] }
  raise "Review changed fixtures" unless actual == YAML.safe_load_file(snapshot)
  root.join("weekend/payments.yml").delete
  expected_failure(root, /Stale fixture: payments/)
  export(root, "weekend", fee: true)
  extra = root.join("weekend/retired.yml")
  extra.write("--- {}\n")
  expected_failure(root, /Unexpected fixture files: retired.yml/)
  extra.delete
  export(root, "office", fee: false)
  export(root, "office", fee: true, check: true)

  3.times do |round|
    [:full, :affected].rotate(round).each do |mode|
      scenarios = mode == :full ? %w[weekend office] : %w[weekend]
      measure(experiment: :generation, mode:, round: round + 1) do
        scenarios.each { |scenario| export(root, scenario, fee: true, check: true) }
      end
    end
  end
  root.join("office/invoices.yml").delete
  export(root, "weekend", fee: true, check: true)
  expected_failure(root, /Stale fixture: invoices/, scenario: "office")
  raise "Missing insurer requests" unless verified.positive?
  report(experiment: :freshness, databases: 2, files: before.size, digest: files_by_database.first,
         changed:, unselected_office_drift_missed: true, verified_http_calls: verified, caught: %w[stale missing obsolete])
end
