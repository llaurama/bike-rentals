require_relative "boot"
require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "rails/test_unit/railtie"
require "sidekiq"
require "flipper"
require "flipper/adapters/memory"
Flipper.configure { |config| config.default { Flipper.new(Flipper::Adapters::Memory.new) } }

module BikeShop
  class Application < Rails::Application
    config.root = ENV.fetch("SHOP_ROOT")
    config.load_defaults 8.1
    config.api_only = true
    config.eager_load = false
    config.active_record.schema_format = :ruby
    config.active_record.dump_schema_after_migration = false
    config.action_dispatch.show_exceptions = :rescuable
    config.log_level = :warn
    config.hosts.clear if Rails.env.test?
  end
end
