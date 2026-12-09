class FulfillReservation < ApplicationService
  def initialize(reservation:, insurance_client: InsuranceClient)
    @insurance_client = insurance_client
    @reservation = reservation
  end

  def call
    return failure(:not_confirmed) unless @reservation.confirmed?
    return failure(:unavailable) if @reservation.rental || !@reservation.bike.available?

    bike = @reservation.bike
    if bike.insured_site?
      reference = @insurance_client.reference(bike)
      return failure(:insurance_denied) unless reference.is_a?(String) && reference.present?
    end

    provider = Flipper.enabled?(:modern_payments) ? "modern" : "legacy"
    @reservation.with_lock(requires_new: true) do
      next failure(:not_confirmed) unless @reservation.confirmed?
      next failure(:unavailable) if @reservation.rental || @reservation.bike_id != bike.id

      book(bike, reference, provider)
    end
  rescue BikeTaken
    failure(:unavailable)
  end

  private

  def book(bike, reference, provider)
    rider = @reservation.rider
    rental = Rental.create!(bike:, rider:, days: @reservation.days, reservation: @reservation)
    amount = price(rental)
    Charge.create!(rental:, amount_cents: amount)
    Policy.create!(rental:, reference:) if reference
    if rider.corporate_account
      Invoice.create!(rental:, corporate_account: rider.corporate_account, amount_cents: amount, status: "open")
    else
      Payment.create!(rental:, amount_cents: amount, provider:, status: "authorized")
    end
    RentalEvent.create!(rental:, kind: "checkout")
    success(rental)
  rescue ActiveRecord::RecordNotUnique
    raise if rental

    raise BikeTaken
  end

  def price(rental)
    base = rental.bike.daily_cents * rental.days
    discount = rental.rider.membership&.discount_for(base).to_i
    quote = Quote.create!(rental:, total_cents: base - discount, status: "finalized")
    QuoteLine.create!(quote:, kind: "base", amount_cents: base)
    QuoteLine.create!(quote:, kind: "discount", amount_cents: -discount) if discount.positive?
    quote.total_cents
  end

  class BikeTaken < StandardError; end
end
