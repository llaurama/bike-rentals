class Rental < ApplicationRecord
  belongs_to :bike
  belongs_to :rider
  belongs_to :reservation, optional: true
  has_one :charge
  has_one :quote
  has_one :payment
  has_one :invoice
  has_one :policy
  has_one :inspection
  has_one :late_fee
  has_many :rental_events
  has_many :extensions
  has_many :exchanges

  scope :active, -> { where(returned_at: nil) }

  def total_days = days + extensions.sum(:days)
  def outstanding_fees_cents = extensions.sum(:amount_cents) + late_fee&.amount_cents.to_i
end
