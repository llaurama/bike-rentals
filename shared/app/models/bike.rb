class Bike < ApplicationRecord
  has_many :rentals

  def available? = !rentals.exists?(returned_at: nil)
end
