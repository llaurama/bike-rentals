# This probe runs in the exporter's temporary schema.
def office_rental
  location = Location.create!(name: "Hill", insurance_required: false)
  bike = Bike.create!(code: "C-2", daily_cents: 2200, location:)
  account = CorporateAccount.create!(name: "Stationery Co")
  rider = Rider.create!(name: "Max", corporate_account: account)
  IdentityCheck.create!(rider:, status: "verified")
  booking = Reserve.call(bike:, rider:, days: 1).value
  FulfillReservation.call(reservation: booking).value
end

def issue_both(order)
  rentals = order.to_h do |key|
    rental = key == :office ? office_rental : open_rental
    raise "Bad #{key} checkout" unless RentalRules.violations(rental).empty?

    [key, rental]
  end
  summary = rentals.transform_values do |rental|
    [rental.bike.code, rental.rider.name, rental.days, rental.charge.amount_cents,
     rental.quote.quote_lines.order(:kind).pluck(:kind, :amount_cents),
     rental.payment&.provider, rental.invoice&.amount_cents, rental.rental_events.order(:kind).pluck(:kind)]
  end
  File.write("business.json", JSON.generate(summary))
  rentals.fetch(:weekend)
end
