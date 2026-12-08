require "redis"

class FileShard < Minitest::Runnable
  def self.run(reporter, options)
    redis = Redis.new
    key = ENV.fetch("LAB_QUEUE")
    output = {}
    allowed = ["contract.rb"] + Dir.chdir(Rails.root.join("../shared/test")) { Dir["cases/*_test.rb"] }
    while (file = redis.lpop(key))
      raise "Unknown test file" unless allowed.include?(file)
      start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      existing = Minitest::Runnable.runnables.dup
      require Rails.root.join("../shared/test", file).to_s
      classes = Minitest::Runnable.runnables - existing
      classes.each { |klass| klass.run(reporter, options) }
      output[file] = {
        seconds: Process.clock_gettime(Process::CLOCK_MONOTONIC) - start,
        tests: classes.sum { |klass| klass.runnable_methods.size }
      }
    end
    File.write(ENV.fetch("SHARD_REPORT"), JSON.generate(output))
  end

  def self.runnable_methods = []
end
