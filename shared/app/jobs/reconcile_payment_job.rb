class ReconcilePaymentJob
  include Sidekiq::Job

  def perform(payment_id)
    payment = Payment.find(payment_id)
    payment.with_lock do
      next unless payment.status == "authorized"

      reference = payment.provider == "modern" ? "capture/#{payment.id}" : "CAP-%08d" % payment.id
      PaymentAttempt.create!(payment:, reference:)
      payment.update!(status: "captured")
    end
  end
end
