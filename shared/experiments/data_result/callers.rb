class ResultPickupsController < PickupController
  def create
    result = PickupResult.call(decode)
    case result
    when PickupResult::Success then head :no_content
    when PickupResult::Failure
      case result.code
      when :not_found then head :not_found
      when :rejected then head :unprocessable_content
      end
    end
  rescue Pickup::InvalidInput
    head :bad_request
  end
end

class ScheduledCollection
  def self.call(reservation_id:, plan_id:)
    command = Pickup::Approve.new(reservation_id:, plan_id:, extras: Pickup::KeepExtras.new)
    result = PickupResult.call(command)
    case result
    when PickupResult::Success then result.value
    when PickupResult::Failure then result.code
    end
  end
end
