class ReturnBike < ApplicationService
  def initialize(rental:, late_days: 0, damaged: false)
    @rental = rental
    @late_days = late_days
    @damaged = damaged
  end

  def call
    return failure(:invalid_return) unless @late_days.is_a?(Integer) && @late_days >= 0 && [true, false].include?(@damaged)

    @rental.with_lock do
      next failure(:already_returned) if @rental.returned_at

      @rental.update!(returned_at: Time.current)
      Inspection.create!(rental: @rental, damaged: @damaged, late_days: @late_days)
      if @late_days.positive?
        LateFee.create!(rental: @rental, amount_cents: @late_days * @rental.bike.daily_cents)
      end
      Claim.create!(policy: @rental.policy, status: "pending") if @damaged && @rental.policy
      RentalEvent.create!(rental: @rental, kind: "return")
      success(@rental)
    end
  end
end
