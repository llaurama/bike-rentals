class RefundPayment < ApplicationService
  def initialize(payment:, amount_cents:)
    @payment = payment
    @amount = amount_cents
  end

  def call
    return failure(:invalid_amount) unless @amount.is_a?(Integer) && @amount.positive?

    @payment.with_lock do
      next failure(:over_refund) if @amount > @payment.refundable_cents
      next failure(:not_captured) unless @payment.status == "captured"

      Refund.create!(payment: @payment, amount_cents: @amount)
      @payment.update!(status: "refunded") if @payment.refundable_cents.zero?
      success(@payment)
    end
  end
end
