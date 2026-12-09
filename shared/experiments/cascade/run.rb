require_relative "http"
require "action_dispatch/testing/integration"

abort "Use bin/cascade-trial" unless Rails.env.test? && ApplicationRecord.connection.current_database == "bikes_service_test_82"
ActiveRecord::Schema.verbose = false
routes = ActionDispatch::Routing::RouteSet.new
routes.draw do
  patch "/reservations/:id", to: "cascade_reservations#update"
  get "/reservations/:id", to: "cascade_reservations#show"
end

def check(actual, expected)
  raise "Expected #{expected.inspect}, got #{actual.inspect}" unless actual == expected
end

def prepare_case
  rider = Rider.create!(name: "Jo")
  bike = Bike.create!(code: "T-#{rider.id}", daily_cents: 1800)
  reservation = Reservation.create!(bike:, rider:, days: 2, status: "pending", channel: "online", estimate_cents: 3600)
  plan = Pickup::Plan.create!(reservation_id: reservation.id, trail: false)
  plan.extras.create!(kind: "helmet", quantity: 1)
  [[1, 1800], [3, 1700], [9, 1500]].each do |days, cents|
    Cascade::Rate.create!(reservation_id: reservation.id, days:, cents:)
  end
  reservation.id
end

config = ActiveRecord::Base.connection_db_config.configuration_hash
schema = "cascade_#{SecureRandom.hex(8)}"
ApplicationRecord.connection.create_schema(schema)
begin
  ActiveRecord::Base.establish_connection(config.merge(schema_search_path: schema))
  db = ApplicationRecord.connection
  load Rails.root.join("db/schema.rb")
  db.add_column(:reservations, :estimate_cents, :integer, null: false)
  db.create_table(:reservation_rates) do |t|
    t.references :reservation, null: false, foreign_key: true
    t.integer :days, null: false
    t.integer :cents, null: false
    t.index [:reservation_id, :days], unique: true
  end
  db.create_table(:pickup_plans) do |t|
    t.references :reservation, null: false, foreign_key: true
    t.boolean :trail, null: false
  end
  db.create_table(:pickup_extras) do |t|
    t.references :plan, null: false, foreign_key: { to_table: :pickup_plans }
    t.string :kind, null: false
    t.integer :quantity, null: false
  end

  %i[joined savepoint partial atomic].product(%i[success invalid rate_crash estimate_crash]).each do |mode, scenario|
    id = prepare_case
    path = "/reservations/#{id}"
    context = Cascade::Context.new(mode, crash: scenario, request_id: "#{mode}-#{scenario}")
    http = ActionDispatch::Integration::Session.new(routes)
    valid = scenario == :success
    invalid = scenario == :invalid
    estimate_fault = scenario == :estimate_crash
    atomic = mode == :atomic
    log_only = %i[joined savepoint].include?(mode)
    http.patch(path, params: { rate: invalid ? 600 : 1300 }, as: :json, env: { "cascade.trial" => context })
    status = http.response.status
    body = http.response.parsed_body
    check(status, valid ? 200 : invalid ? 422 : 500)
    check(body.fetch("saved"), valid ? "all" : atomic ? "none" : "partial")
    check(body.fetch("request_id"), context.request_id)
    check(body.fetch("error"), if invalid
      { "code" => "invalid_rate", "field" => "rates[9].cents", "message" => "Day-9 rate must be between 1000 and 5000 cents" }
    elsif !valid
      { "code" => "internal_error", "field" => nil, "message" => "Pickup update failed" }
    end)

    pid = ApplicationRecord.connection.raw_connection.backend_pid
    ActiveRecord::Base.connection_pool.disconnect!
    raise "Expected a fresh database session" if ApplicationRecord.connection.raw_connection.backend_pid == pid
    http.get(path)
    check(http.response.status, 200)
    state = http.response.parsed_body
    old = [[1, 1800], [3, 1700], [9, 1500]]
    rates = if valid || (estimate_fault && log_only)
      [[1, 1600], [7, 1400], [9, 1300]]
    elsif mode == :joined
      [[1, 1600], [7, 1400], [9, 1500]]
    else
      old
    end
    retained_parent = valid || !atomic
    check(state, { "days" => retained_parent ? 9 : 2, "rates" => rates, "estimate" => valid ? 11700 : 3600,
                   "helmets" => retained_parent ? 2 : 1, "status" => valid ? "confirmed" : "pending" })
    steps = [:parent, :pricing, :rates]
    steps << :estimate if valid || estimate_fault
    steps << :gear if retained_parent
    steps << :confirm if valid
    check(context.steps, steps)
    log_lines = context.logs.string.lines
    expected_layers = valid || !log_only ? [] : (estimate_fault ? %w[pricing orchestrator] : %w[rates pricing orchestrator])
    check(log_lines.map { |line| line.split(context.request_id + " ").last.split.first }, expected_layers)
    log_count = log_lines.size
    check(log_count, log_only && !valid ? (estimate_fault ? 2 : 3) : 0)
    check(context.reports.size, !valid && !invalid && !log_only ? 1 : 0)
    context.reports.each do |event|
      check(event.values_at(:original, :type, :handled, :request_id), [true, "NoMethodError", mode == :partial, context.request_id])
      raise "Missing original stack" unless event.fetch(:origin).include?(estimate_fault ? "check_estimate" : "check_provider_price")
    end
    puts JSON.generate(mode:, scenario:, status:, response: body, refetch: state, steps:, log_count:, reports: context.reports)
  end
ensure
  ActiveRecord::Base.establish_connection(config)
  ApplicationRecord.connection.drop_schema(schema, force: :cascade)
end
