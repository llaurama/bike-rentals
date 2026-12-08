class RentalTotalsTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  {
    none: [[], 2, 0],
    extra_day: [[[1, 1800]], 3, 1800],
    rate_change: [[[1, 1800], [2, 4300]], 5, 6100],
    full_term: [[[4, 7200], [3, 5100], [5, 9450]], 14, 21_750]
  }.each do |scenario, (extensions, days, price)|
    [0, 900, 1800, 5400].each do |fee|
      test "#{scenario} extensions with #{fee} cents late fees" do
        rental = open_rental
        extensions.each { |term, amount| rental.extensions.create!(days: term, amount_cents: amount) }
        if fee.positive?
          rental.update!(returned_at: Time.current)
          rental.create_late_fee!(amount_cents: fee)
        end
        assert_equal days, rental.reload.total_days
        assert_equal price + fee, rental.outstanding_fees_cents
      end
    end
  end

  [nil, false, true].each do |required|
    [:unused, :returned, :active, :rented_again].each do |history|
      test "availability after #{history} with coverage #{required.inspect}" do
        location = Location.create!(name: "North", insurance_required: required) unless required.nil?
        bike = Bike.create!(code: "North-1", daily_cents: 1900, location:)
        rider = Rider.create!(name: "Cleo")
        if %i[returned rented_again].include?(history)
          Rental.create!(bike:, rider:, days: 2, returned_at: 1.day.ago)
        end
        Rental.create!(bike:, rider:, days: 1) if %i[active rented_again].include?(history)
        assert_equal %i[unused returned].include?(history), bike.available?
        assert_equal required == true, bike.insured_site?
        assert_equal %i[active rented_again].include?(history), Rental.active.exists?(bike:)
      end
    end
  end
end
