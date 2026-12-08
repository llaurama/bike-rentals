class Quote < ApplicationRecord
  belongs_to :rental
  has_many :quote_lines

  def balanced? = total_cents == quote_lines.sum(:amount_cents)
end
