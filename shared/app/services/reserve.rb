class Reserve < ApplicationService
  def initialize(bike:, rider:, days:, channel: "online", partner: nil, external_id: nil)
    @bike = bike
    @rider = rider
    @days = days
    @channel = channel
    @partner = partner
    @external_id = external_id
  end

  def call
    return failure(:invalid_days) unless @days.is_a?(Integer) && @days.between?(1, 14)
    return failure(:invalid_channel) unless Reservation::CHANNELS.include?(@channel)
    if @channel == "partner"
      return failure(:missing_partner) unless @partner && @external_id.present?
      return failure(:duplicate) if @partner.partner_bookings.exists?(external_id: @external_id)
    end
    return failure(:unavailable) unless @bike.available?

    identity = @rider.identity_check&.status
    return failure(:rejected) if identity == "rejected"

    Reservation.transaction(requires_new: true) do
      reservation = Reservation.create!(bike: @bike, rider: @rider, days: @days, channel: @channel,
                                        status: identity == "pending" ? "pending" : "confirmed")
      if @channel == "partner"
        PartnerBooking.create!(reservation:, partner: @partner, external_id: @external_id)
      end
      success(reservation)
    end
  rescue ActiveRecord::RecordNotUnique
    raise unless @channel == "partner" && @partner.partner_bookings.exists?(external_id: @external_id)

    failure(:duplicate)
  end
end
