class PaymentTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  def payment_for(provider, status)
    rental = open_rental
    payment = rental.payment || rental.build_payment(amount_cents: 3600)
    payment.update!(status:, provider:)
    payment
  end

  %w[legacy modern].each do |provider|
    %w[authorized captured refunded failed].product([:once, :retry]).each do |status, delivery|
      test "#{provider} #{status} capture #{delivery}" do
        payment = payment_for(provider, status)
        ReconcilePaymentJob.perform_async(payment.id)
        ReconcilePaymentJob.perform_async(payment.id) if delivery == :retry
        ReconcilePaymentJob.drain
        if status == "authorized"
          assert_equal "captured", payment.reload.status
          reference = payment.payment_attempts.sole.reference
          expected = provider == "modern" ? "capture/#{payment.id}" : "CAP-#{payment.id.to_s.rjust(8, "0")}"
          assert_equal expected, reference
        else
          assert_equal status, payment.reload.status
          assert_empty payment.payment_attempts
        end
      end
    end

    [0, 1, 1800, 3599].product([:one_cent, :remaining, :excess]).each do |prior, refund|
      next if prior == 3599 && refund == :one_cent

      test "#{provider} refunds #{refund} with #{prior} cents previously refunded" do
        payment = payment_for(provider, "captured")
        payment.refunds.create!(amount_cents: prior) if prior.positive?
        remaining = 3600 - prior
        amount = { one_cent: 1, remaining:, excess: remaining + 1 }.fetch(refund)
        result = RefundPayment.call(payment:, amount_cents: amount)
        if refund == :excess
          assert_equal :over_refund, result.code
          assert_equal remaining, payment.reload.refundable_cents
        else
          assert result.success?
          assert_equal remaining - amount, payment.reload.refundable_cents
          assert_equal amount == remaining ? "refunded" : "captured", payment.status
        end
      end
    end

    %w[authorized failed].each do |status|
      test "#{provider} refuses a refund on #{status} funds" do
        payment = payment_for(provider, status)
        assert_equal :not_captured, RefundPayment.call(payment:, amount_cents: 1).code
        assert_empty payment.refunds
      end
    end
  end

  [-1, 0, 1.5, nil, "1", true].each do |amount|
    test "refund rejects #{amount.inspect} cents" do
      payment = payment_for("legacy", "captured")
      assert_equal :invalid_amount, RefundPayment.call(payment:, amount_cents: amount).code
      assert_empty payment.refunds
    end
  end
end
