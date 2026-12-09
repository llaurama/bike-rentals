# Four consumer groups can change setup independently in one test process.
module GroupSetup
  include SetupRental

  def receipt_rental = open_rental

  def validation_inputs
    rental = open_rental
    [rental.bike, rental.rider]
  end

  def report_bikes
    first = open_rental.bike
    others = [900, 1500, 2100].map do |rate|
      Bike.create!(code: "Report-#{rate}", daily_cents: rate)
    end
    [first, *others].map(&:id)
  end

  def workflow_rental = open_rental
end

module InMemoryValidation
  def validation_inputs = [Bike.new, Rider.new]
end

module BulkReport
  def report_bikes
    rows = [1800, 900, 1500, 2100].map { |rate| { code: "Report-#{rate}", daily_cents: rate } }
    Bike.insert_all!(rows, returning: %w[id]).rows.flatten
  end
end

module FreshWorkflow
  def workflow_rental
    location = Location.create!(name: "Harbor", insurance_required: true)
    bike = Bike.create!(code: "TRIAL", daily_cents: 1800, location:)
    rider = Rider.create!(name: "Jo")
    stub_request(:get, "https://insurance.example.test/coverage/TRIAL")
      .to_return(body: { reference: "POL-TRIAL", deductible_cents: 0 }.to_json)
    reservation = Reserve.call(rider:, bike:, days: 2).value
    FulfillReservation.call(reservation:).value
  end
end

module SavedReceipt
  def receipt_rental = rentals(:weekend)
end
