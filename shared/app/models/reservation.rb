class Reservation < ApplicationRecord
  belongs_to :bike
  belongs_to :rider
  has_one :rental
  has_one :cancellation
  has_one :partner_booking

  CHANNELS = %w[online partner walk_in].freeze

  def confirmed? = status == "confirmed"
end
