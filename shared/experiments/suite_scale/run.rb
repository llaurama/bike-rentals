require "active_record/fixtures"
require "minitest"
require "redis"
require "tmpdir"

abort "Use the generated test app, slot 73" unless Rails.env.test? &&
  ApplicationRecord.connection.current_database == "bikes_generated_test_73"

module ScaleTrial
  FILES = 24
  SCENARIOS = 100
  def self.now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def self.write_fixtures(dir)
    rows = Hash.new { |h, k| h[k] = {} }
    (1..SCENARIOS).each do |id|
      days = 1 + id % 7
      rate = 1000 + id
      rows["riders"][id.to_s] = { "id" => id, "name" => "Rider #{id}" }
      rows["bikes"][id.to_s] = { "id" => id, "code" => "Bike-#{id}", "daily_cents" => rate }
      rows["rentals"][id.to_s] = { "id" => id, "rider_id" => id, "bike_id" => id, "days" => days }
      rows["charges"][id.to_s] = { "id" => id, "rental_id" => id, "amount_cents" => days * rate }
    end
    rows.each { |table, data| File.write(File.join(dir, "#{table}.yml"), YAML.dump(data)) }
    rows.keys
  end

  def self.write_files(dir, count)
    # Concentrate long files every fourth position to model a poor static split.
    weights = Array.new(FILES) { |i| i % 4 == 0 ? 5 : 1 }
    start = 0
    weights.each_with_index.map do |_, i|
      stop = count * weights.take(i + 1).sum / weights.sum
      path = File.join(dir, "receipt_#{i}.rb")
      File.write(path, <<~CODE)
        class ReceiptFile#{i} < ScaleTrial::ReceiptCase
          (#{start}...#{stop}).each do |sample|
            define_method("test_receipt_\#{sample}") { check_receipt(sample) }
          end
        end
      CODE
      start = stop
      path
    end
  end

  class ReceiptCase < Minitest::Test
    class_attribute :rentals
    def check_receipt(sample)
      id = 1 + sample % SCENARIOS
      rental = sample % 5 == 0 ? Rental.find(id) : rentals.fetch(id)
      receipt = ReceiptPresenter.new(rental).as_json
      assert_equal "Rider #{id}", receipt.fetch(:rider)
      assert_equal (1 + id % 7) * (1000 + id), receipt.fetch(:amount_cents)
    end
  end

  def self.worker(schema, queue_key, dir, tables, files)
    db = ApplicationRecord.connection
    db.schema_search_path = schema
    start = now
    ActiveRecord::FixtureSet.reset_cache
    ActiveRecord::FixtureSet.create_fixtures(dir, tables)
    ReceiptCase.rentals = Rental.includes(:bike, :rider, :charge).index_by(&:id)
    setup = now - start
    redis = Redis.new
    samples = {}
    while (path = redis.lpop(queue_key))
      raise "Duplicate file in worker" if samples.key?(path)
      t = now
      load path
      index = files.index(path) or raise "Unexpected file"
      klass = Object.const_get("ReceiptFile#{index}")
      methods = klass.runnable_methods
      methods.each do |name|
        result = Minitest.run_one_method(klass, name)
        raise result.failures.map(&:message).join unless result.passed? && result.assertions == 2
      end
      samples[path] = [methods.size, now - t]
    end
    { fixtures: setup, files: samples, finish: now }
  end

  def self.run(mode, schemas, dir, tables, files, history, count, round)
    redis = Redis.new
    prefix = "scale:#{SecureRandom.hex(8)}"
    keys = schemas.each_index.map { |i| mode == "queue" ? prefix : "#{prefix}:#{i}" }
    loads = Array.new(keys.size, 0.0)
    order = mode == "timing" ? files.sort_by { |file| -history.fetch(file) } : files
    start = now
    order.each_with_index do |file, i|
      slot = mode == "timing" ? loads.index(loads.min) : i % keys.size
      loads[slot] += history.fetch(file, 0)
      redis.rpush(keys[slot], file)
      redis.expire(keys[slot], 600)
    end
    pids = schemas.each_with_index.map do |schema, i|
      fork do
        begin
          report = ApplicationRecord.uncached { worker(schema, keys[i], dir, tables, files) }
          File.write(File.join(dir, "worker-#{i}"), JSON.generate(report))
          exit! 0
        rescue StandardError => e
          warn e.full_message
          exit! 1
        end
      end
    end
    raise "Worker failed" unless pids.map { |pid| Process.wait2(pid).last }.all?(&:success?)
    reports = schemas.each_index.map { |i| JSON.parse(File.read(File.join(dir, "worker-#{i}"))) }
    seen = reports.flat_map { |r| r.fetch("files").keys }
    detail = reports.map { |r| r.fetch("files") }.reduce(&:merge)
    raise "Wrong files or count" unless seen.sort == files.sort && detail.values.sum(&:first) == count
    ends = reports.map { |r| r.fetch("finish") }
    puts JSON.generate(mode:, workers: schemas.size, count:, round:, seconds: ends.max - start,
                       gap: ends.max - ends.min, fixture_seconds: reports.map { |r| r.fetch("fixtures") },
                       worker_tests: reports.map { |r| r.fetch("files").values.sum(&:first) })
    detail.transform_values(&:last)
  ensure
    redis.del(*keys.uniq) if keys
    redis.close
  end
end

$stdout.sync = true
Minitest.seed = 42
ActiveRecord::Schema.verbose = false
pool = ApplicationRecord.connection_pool
schemas = []
begin
  db = ApplicationRecord.connection
  4.times do
    schema = "scale_#{SecureRandom.hex(8)}"
    db.create_schema(schema)
    schemas << schema
    db.schema_search_path = schema
    load Rails.root.join("db/schema.rb")
  end
  pool.disconnect!
  Dir.mktmpdir do |dir|
    tables = ScaleTrial.write_fixtures(dir)
    ENV.fetch("SIZES", "5000,20000").split(",").map { |s| Integer(s) }.each do |count|
      files = ScaleTrial.write_files(dir, count)
      history = ScaleTrial.run("serial", schemas.take(1), dir, tables, files, {}, count, 0)
      Integer(ENV.fetch("ROUNDS", "3")).times do |i|
        [2, 4].rotate(i % 2).each do |workers|
          %w[static timing queue].rotate(i).each do |mode|
            ScaleTrial.run(mode, schemas.take(workers), dir, tables, files, history, count, i + 1)
          end
        end
      end
    end
  end
ensure
  db = ApplicationRecord.connection
  db.schema_search_path = "public"
  schemas.reverse_each { |schema| db.drop_schema(schema, force: :cascade) }
end
