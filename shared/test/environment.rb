ENV["RAILS_ENV"] = "test"
require_relative "../boot"
if ENV["COVERAGE"]
  require "simplecov"
  SimpleCov.root Dir.pwd
  SimpleCov.coverage_dir File.expand_path("coverage", Dir.pwd)
  SimpleCov.start { cover "app/**/*.rb" }
end
require File.expand_path("config/environment", Dir.pwd)
require "rails/test_help"
require "mocha/minitest"
require "webmock/minitest"
require "vcr"
require "sidekiq/testing"
require "test_prof" if ENV["TEST_PROF"]
require_relative "rental_rules"
WebMock.disable_net_connect!
Sidekiq::Testing.fake!
VCR.configure do |config|
  config.cassette_library_dir = File.expand_path("cassettes", __dir__)
  config.hook_into :webmock
  config.default_cassette_options = { record: :none }
  config.allow_http_connections_when_no_cassette = true
end

class ActiveSupport::TestCase
  parallelize(workers: Integer(ENV.fetch("LAB_WORKERS")), threshold: 0) if ENV["LAB_WORKERS"]

  teardown do
    Sidekiq::Worker.clear_all
    Flipper.disable(:modern_payments) if Flipper.enabled?(:modern_payments)
  end
end
