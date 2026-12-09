class PickupController < ActionController::API
  def create
    Pickup::Update.call(decode)
    head :no_content
  rescue Pickup::InvalidInput
    head :bad_request
  rescue ActiveRecord::RecordNotFound
    head :not_found
  rescue Pickup::Rejected
    head :unprocessable_content
  end

  private

  def decode
    body = JSON.parse(request.raw_post)
    raise Pickup::InvalidInput unless body.is_a?(Hash)
    reservation_id = Pickup::Payload.integer(body.fetch("reservation_id"))
    plan_id = Pickup::Payload.integer(body.fetch("plan_id"))
    extras = Pickup::Payload.extras(body)
    case body.fetch("operation")
    when "save" then Pickup::Save.new(reservation_id:, plan_id:, extras:)
    when "approve" then Pickup::Approve.new(reservation_id:, plan_id:, extras:)
    else raise Pickup::InvalidInput
    end
  rescue KeyError, JSON::ParserError
    raise Pickup::InvalidInput
  end
end
