class MembershipPricingTest < ActiveSupport::TestCase
  rates = [1, 5, 10, 25, 50]
  discounts = {
    1 => [0, 0, 0, 0, 0],
    99 => [0, 4, 9, 24, 49],
    100 => [1, 5, 10, 25, 50],
    101 => [1, 5, 10, 25, 50],
    1799 => [17, 89, 179, 449, 899],
    3600 => [36, 180, 360, 900, 1800],
    25_199 => [251, 1259, 2519, 6299, 12_599]
  }

  discounts.each do |price, amounts|
    rates.zip(amounts).each do |percent, expected|
      test "#{percent} percent of #{price} cents rounds down to #{expected}" do
        plan = Membership.new(discount_percent: percent)
        assert_equal expected, plan.discount_for(price)
      end
    end
  end
end

class QuoteBalanceTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  {
    base: [3600, { base: 3600 }],
    discounted: [3240, { base: 3600, discount: -360 }],
    taxable: [3780, { base: 3600, tax: 180 }],
    insured: [4115, { base: 3600, insurance: 350, tax: 165 }],
    package: [3712, { base: 3600, discount: -360, insurance: 350, tax: 122 }]
  }.each do |name, (expected, components)|
    [-1, 0, 1].each do |delta|
      test "#{name} quote with #{delta} cents discrepancy" do
        rental = open_rental
        quote = rental.quote || rental.create_quote!(status: "draft", total_cents: expected)
        QuoteLine.where(quote:).delete_all
        quote.update!(total_cents: expected + delta)
        components.each { |kind, amount| quote.quote_lines.create!(kind:, amount_cents: amount) }
        assert_equal delta.zero?, quote.reload.balanced?
      end
    end
  end
end
