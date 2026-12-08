class Invoice < ApplicationRecord
  belongs_to :rental
  belongs_to :corporate_account
end
