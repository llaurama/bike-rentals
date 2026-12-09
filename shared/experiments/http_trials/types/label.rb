class Coverage
  def initialize(deductible_cents)
    @deductible_cents = deductible_cents
  end

  attr_reader :deductible_cents
end

class DeductibleLabel
  def self.text(coverage)
    cents = coverage.deductible_cents
    return "Unknown" if cents.nil?

    "#{cents.div(100)} dollars"
  end
end
