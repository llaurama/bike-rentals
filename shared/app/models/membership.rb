class Membership < ApplicationRecord
  belongs_to :rider

  def discount_for(cents) = cents * discount_percent / 100
end
