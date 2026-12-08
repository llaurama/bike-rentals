class Payment < ApplicationRecord
  belongs_to :rental
  has_many :refunds
  has_many :payment_attempts

  def refundable_cents = amount_cents - refunds.sum(:amount_cents)
end
