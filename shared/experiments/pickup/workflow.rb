module Pickup
  class ScheduledPickup
    def self.call(reservation_id:, plan_id:)
      command = Approve.new(reservation_id:, plan_id:, extras: KeepExtras.new)
      Update.call(command)
    end
  end
end
