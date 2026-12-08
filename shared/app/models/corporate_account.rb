class CorporateAccount < ApplicationRecord
  has_many :riders
  has_many :invoices
end
