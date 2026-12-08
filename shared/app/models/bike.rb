class Bike < ApplicationRecord
  belongs_to :location, optional: true
  has_many :rentals
  has_many :reservations

  def available? = !rentals.exists?(returned_at: nil)
  def insured_site? = location&.insurance_required? || false
end
