class Rider < ApplicationRecord
  belongs_to :corporate_account, optional: true
  has_many :rentals
  has_many :reservations
  has_one :membership
  has_one :identity_check
end
