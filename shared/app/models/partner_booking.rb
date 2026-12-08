class PartnerBooking < ApplicationRecord
  belongs_to :partner
  belongs_to :reservation
end
