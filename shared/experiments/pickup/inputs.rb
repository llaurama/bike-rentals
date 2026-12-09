module Pickup
  class KeepExtras; end
  Extra = Data.define(:id, :kind, :quantity)
  ReplaceExtras = Data.define(:items)
  Save = Data.define(:reservation_id, :plan_id, :extras)
  Approve = Data.define(:reservation_id, :plan_id, :extras)
  class InvalidInput < StandardError; end
  class Rejected < StandardError; end
end
