class Rental < ApplicationRecord
  belongs_to :bike
  belongs_to :rider
  has_one :charge
end
