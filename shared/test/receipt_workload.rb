require_relative "count_sql" if ENV["COUNT_SQL"]
class ReceiptWorkload < ActionDispatch::IntegrationTest
  include SetupRental
  fixtures :all

  100.times do |i|
    test "receipt sample #{i}" do
      rental = open_rental.reload
      get "/rentals/#{rental.id}"
      assert_response :ok
      assert_equal 3600, response.parsed_body["amount_cents"]
    end
  end
end
