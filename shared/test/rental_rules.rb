module RentalRules
  def self.violations(rental)
    rental.reload
    errors = []
    errors << :active unless rental.returned_at.nil? && Rental.active.where(bike: rental.bike).ids == [rental.id]
    amount = rental.charge&.amount_cents
    errors << :charge unless amount&.positive?

    reservation = rental.reservation
    unless reservation&.confirmed? && reservation.rider_id == rental.rider_id &&
           reservation.days == rental.days && reservation.bike_id == (rental.exchanges.order(:id).first&.previous_bike_id || rental.bike_id)
      errors << :reservation
    end
    errors << :partner_booking if reservation&.channel == "partner" && !reservation.partner_booking

    quote = rental.quote
    errors << :quote unless quote&.status == "finalized" && quote.total_cents == amount && quote.balanced?
    errors << :checkout_event unless rental.rental_events.where(kind: "checkout").one?
    errors << :policy if rental.bike.insured_site? && rental.policy&.reference.blank?

    account = rental.rider.corporate_account
    if account
      invoice = rental.invoice
      errors << :invoice unless invoice && invoice.corporate_account == account && invoice.amount_cents == amount && invoice.status == "open"
      errors << :unexpected_authorization if rental.payment
    else
      errors << :unexpected_invoice if rental.invoice
      payment = rental.payment
      errors << :payment unless payment && payment.amount_cents == amount && %w[authorized captured].include?(payment.status)
    end
    errors
  end
end
