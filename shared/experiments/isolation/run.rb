require "tmpdir"

abort "Use the generated test app, slot 74" unless Rails.env.test? &&
  ApplicationRecord.connection.current_database == "bikes_generated_test_74"
ActiveRecord::Schema.verbose = false
$stdout.sync = true

# Each worker owns a schema until every assigned file has run, including repetitions.
def run_isolation_worker(files, transactions, path)
  require "rails/test_help"
  require_relative "write_rider"
  require_relative "read_riders"

  db = ApplicationRecord.connection
  schema = "isolation_#{SecureRandom.hex(8)}"
  db.create_schema(schema)
  begin
    db.schema_search_path = schema
    load Rails.root.join("db/schema.rb")
    WriteRider.use_transactional_tests = transactions
    classes = { "write_rider" => WriteRider, "read_riders" => ReadRiders }
    Minitest.seed = 42
    results = files.map do |file|
      klass = classes.fetch(file)
      result = Minitest.run_one_method(klass, klass.runnable_methods.fetch(0))
      raise result.failures.map(&:message).join if result.error?
      if result.failure && !result.failure.message.include?("guest from an earlier test")
        raise result.failure.message
      end
      { file:, passed: result.passed? }
    end
    File.write(path, JSON.generate(results))
  ensure
    db.schema_search_path = "public"
    db.drop_schema(schema, force: :cascade)
  end
end

def probe(label, groups, transactions:, expected_failures:, seed: nil)
  Dir.mktmpdir do |dir|
    pids = groups.each_with_index.map do |files, i|
      fork do
        begin
          run_isolation_worker(files, transactions, File.join(dir, i.to_s))
          exit! 0
        rescue StandardError => e
          warn e.full_message
          exit! 1
        end
      end
    end
    raise "Worker error" unless pids.map { |pid| Process.wait2(pid).last }.all?(&:success?)
    results = groups.each_index.map { |i| JSON.parse(File.read(File.join(dir, i.to_s))) }
    failures = results.flatten.count { |r| !r.fetch("passed") }
    raise "Unexpected failure count for #{label}: #{failures}" unless failures == expected_failures
    puts JSON.generate(label:, seed:, transactions:, results:)
  end
end

ApplicationRecord.connection_pool.disconnect!
files = %w[read_riders write_rider]
files.each { |file| probe("alone", [[file]], transactions: false, expected_failures: 0) }
[1, 2, 3, 4].each do |seed|
  order = files.shuffle(random: Random.new(seed))
  probe("shuffled", [order], transactions: false, expected_failures: order.first == "write_rider" ? 1 : 0, seed:)
end
probe("repeated", [files * 2], transactions: false, expected_failures: 1)
probe("parallel", files.map { |file| [file] }, transactions: false, expected_failures: 0)
probe("fixed", [files.reverse * 2], transactions: true, expected_failures: 0)
