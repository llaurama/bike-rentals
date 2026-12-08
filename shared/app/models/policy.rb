class Policy < ApplicationRecord
  belongs_to :rental
  has_one :claim
end
