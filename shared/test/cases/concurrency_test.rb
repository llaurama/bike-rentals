class ConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @bike = Bike.create!(code: "race-#{SecureRandom.uuid}", daily_cents: 1475)
    @riders = %w[Lee Bea].map { |name| Rider.create!(name:) }
  end

  teardown do
    rentals = Rental.where(bike: @bike)
    Charge.where(rental: rentals).delete_all
    rentals.delete_all
    @riders.each(&:delete)
    @bike.delete
  end

  test "two connections compete for one bike and commit only one charge" do
    ready = Queue.new
    start = Queue.new
    writers = @riders.map do |rider|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          bike = Bike.find(@bike.id)
          ready << connection.select_value("SELECT pg_backend_pid()")
          start.pop
          Checkout.call(bike:, rider:, days: 3)
        end
      end
    end

    begin
      backends = writers.map { ready.pop(timeout: 10) }
      refute_includes backends, nil
      assert_equal 2, backends.uniq.size
    ensure
      start.close
      writers.each(&:join)
    end

    results = writers.map(&:value)
    assert_equal 1, results.count(&:success?)
    assert_equal [:unavailable], results.filter_map(&:code)
    rental = @bike.rentals.sole
    assert_equal results.find(&:success?).value.id, rental.id
    assert_equal [4425], Charge.where(rental:).pluck(:amount_cents)
  end

  test "a failed charge leaves no committed rental and a later checkout succeeds" do
    @bike.update!(daily_cents: 2_000_000_000)
    assert_raises(ActiveModel::RangeError) do
      Checkout.call(bike: @bike, rider: @riders.first, days: 2)
    end
    assert_empty @bike.rentals.reload
    @bike.update!(daily_cents: 1475)
    result = Checkout.call(bike: @bike, rider: @riders.last, days: 1)
    assert result.success?
    assert_equal @riders.last, @bike.rentals.reload.sole.rider
  end
end
