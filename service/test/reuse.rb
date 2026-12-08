require_relative "test_helper"

module RentalScope
  extend SetupRental
  MODE = ENV.fetch("REUSE")
  @builds = 0

  def self.start
    @id = open_rental.id
    @builds += 1
  end

  def self.fetch
    Rental.find(@id)
  end

  def self.scope
    ApplicationRecord.transaction(requires_new: true) do
      yield
      raise ActiveRecord::Rollback
    end
  end

  def self.verify
    expected = { "worker" => 1, "class" => 4, "test" => 100 }.fetch(MODE)
    raise "Wrong build count" unless @builds == expected
    raise "Leaked bike" if Bike.exists?(code: "T-7")
    puts "#{MODE}: #{@builds} checkouts, no rows left"
  end
end

class RentalBatch < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  def self.run(reporter, options)
    return super if self == RentalBatch || RentalScope::MODE != "class"

    RentalScope.scope do
      RentalScope.start
      super
    end
  end

  def run
    result = nil
    RentalScope.scope do
      RentalScope.start if RentalScope::MODE == "test"
      result = super
    end
    result
  end
end

4.times do |batch|
  klass = Class.new(RentalBatch)
  Object.const_set("ReceiptBatch#{batch}", klass)
  25.times do |index|
    klass.test("receipt #{index}") do
      rental = RentalScope.fetch
      assert_nil rental.returned_at
      assert_equal 1800, rental.bike.daily_cents
      rental.bike.update!(daily_cents: 1900 + index)
      post "/rentals/#{rental.id}/close"
      assert_response :ok
      assert_equal 3600, response.parsed_body["amount_cents"]
      assert_not_nil rental.reload.returned_at
    end
  end
end

if RentalScope::MODE == "worker"
  ApplicationRecord.connection.begin_transaction(joinable: false)
  RentalScope.start
end

Minitest.after_run do
  ApplicationRecord.connection.rollback_transaction if RentalScope::MODE == "worker"
  RentalScope.verify
end
