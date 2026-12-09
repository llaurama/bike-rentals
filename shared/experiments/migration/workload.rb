require File.expand_path("test/test_helper", Dir.pwd)
require_relative "setup"
trial_setup = Rails.root.join("test/trial_setup.rb")
require trial_setup if trial_setup.exist?

class MigrationWorkload < ActiveSupport::TestCase
  include GroupSetup
  fixtures :all

  Integer(ENV.fetch("TRIAL_COPIES", "1")).times do |i|
    test "receipt sample #{i}" do
      rental = receipt_rental
      assert_equal Integer(ENV.fetch("TRIAL_PRICE", "3600")), ReceiptPresenter.new(rental).as_json[:amount_cents], "receipt price"
    end

    test "validation sample #{i}" do
      bike, rider = validation_inputs
      assert_equal :invalid_days, Checkout.call(bike:, rider:, days: 0).code
    end

    test "report sample #{i}" do
      assert_equal 6300, Bike.where(id: report_bikes).sum(:daily_cents)
    end

    test "workflow sample #{i}" do
      rental = workflow_rental
      assert_equal Integer(ENV.fetch("TRIAL_PRICE", "3600")), rental.charge.amount_cents, "workflow price"
      assert ReturnBike.call(rental:, late_days: 31).success?
      assert_equal Integer(ENV.fetch("TRIAL_LATE_DAYS", "31")) * 1800, rental.reload.late_fee.amount_cents, "late fee"
      assert rental.bike.available?
    end
  end
end
