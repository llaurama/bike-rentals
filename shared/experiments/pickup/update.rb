module Pickup
  class Plan < ApplicationRecord
    self.table_name = "pickup_plans"
    has_many :extras, class_name: "Pickup::PlanExtra", foreign_key: :plan_id
  end
  class PlanExtra < ApplicationRecord
    self.table_name = "pickup_extras"
  end

  class Update
    def self.call(command)
      reservation = Reservation.find(command.reservation_id)
      reservation.with_lock(requires_new: true) do
        raise Rejected, "Already collected" if reservation.rental
        plan = Plan.where(reservation_id: reservation.id).find(command.plan_id)
        case command.extras
        when ReplaceExtras then replace(plan, command.extras.items)
        when KeepExtras then nil
        else raise InvalidInput
        end
        case command
        when Save then plan
        when Approve
          raise Rejected, "Trail pickup needs a helmet" if plan.trail? && !plan.extras.exists?(kind: "helmet")
          result = FulfillReservation.call(reservation:)
          raise Rejected, result.code.to_s if result.failure?
          plan.update!(rental_id: result.value.id)
          plan
        else raise InvalidInput
        end
      end
    end

    def self.replace(plan, items)
      ids = items.filter_map(&:id)
      raise Rejected, "Duplicate extra ID" unless ids.uniq == ids
      kept = items.map do |item|
        raise Rejected, "Invalid extra" unless item.kind.present? && item.quantity.positive?
        extra = item.id ? plan.extras.find(item.id) : plan.extras.build
        extra.update!(kind: item.kind, quantity: item.quantity)
        extra.id
      end
      plan.extras.where.not(id: kept).delete_all
    end
    private_class_method :replace
  end
end
