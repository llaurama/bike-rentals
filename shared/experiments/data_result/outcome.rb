module PickupResult
  Success = Data.define(:value)
  Failure = Data.define(:code)

  def self.call(command)
    plan = Pickup::Update.call(command)
    Success.new(plan.id)
  rescue Pickup::Rejected
    Failure.new(:rejected)
  rescue ActiveRecord::RecordNotFound
    Failure.new(:not_found)
  end
end
