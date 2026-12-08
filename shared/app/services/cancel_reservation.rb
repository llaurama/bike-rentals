class CancelReservation < ApplicationService
  def initialize(reservation:)
    @reservation = reservation
  end

  def call
    @reservation.with_lock do
      next failure(:already_cancelled) if @reservation.status == "cancelled"
      next failure(:already_collected) if @reservation.rental

      @reservation.update!(status: "cancelled")
      Cancellation.create!(reservation: @reservation, cancelled_at: Time.current)
      success(@reservation)
    end
  end
end
