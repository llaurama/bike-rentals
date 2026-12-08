class ResolveClaim < ApplicationService
  def initialize(claim:, decision:)
    @claim = claim
    @decision = decision
  end

  def call
    return failure(:invalid_decision) unless %w[approved rejected].include?(@decision)

    @claim.with_lock do
      next failure(:already_resolved) unless @claim.status == "pending"

      @claim.update!(status: @decision)
      RentalEvent.create!(rental: @claim.policy.rental, kind: "claim_#{@decision}")
      success(@claim)
    end
  end
end
