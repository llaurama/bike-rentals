module Releases
  SERVICE = "shared/app/services/fulfill_reservation.rb"
  RECIPE = "shared/test/build_checkout.rb"
  CLIENT = "shared/app/services/insurance_client.rb"
  CALLER = "shared/test/cases/audit_test.rb"
  MANUAL = "manual/test/fixtures"
  GENERATED = "generated/test/fixtures"

  def edit(path, before, after)
    text = File.read(path)
    raise "Expected one match in #{path}" unless text.scan(before).size == 1
    File.write(path, text.sub(before) { after })
  end

  def evolve(name)
    case name
    when :late_fee
      @late_days = 30
      edit("shared/app/services/return_bike.rb", "@late_days * @rental.bike.daily_cents",
           "(@late_days > 30 ? @late_days - 1 : @late_days) * @rental.bike.daily_cents")
    when :tax
      edit(SERVICE, 'kind: "base", amount_cents: base)', 'kind: "base", amount_cents: base - tax)
    QuoteLine.create!(quote:, kind: "tax", amount_cents: tax) if tax.positive?')
      edit(SERVICE, "    QuoteLine.create!(quote:, kind: \"base\"", '    tax = rental.bike.location&.name == "Harbor" ? base / 12 : 0
    QuoteLine.create!(quote:, kind: "base"')
      @terms["lines"] = { "base" => 3300, "tax" => 300 }
    when :provider
      edit(SERVICE, "Flipper.enabled?(:modern_payments)", '(bike.location&.name == "Harbor" || Flipper.enabled?(:modern_payments))')
      @terms["provider"] = "modern"
    when :disclosure
      edit(SERVICE, "    success(rental)", '    RentalEvent.create!(rental:, kind: "price_disclosed") if bike.location&.name == "Harbor"
    success(rental)')
      @terms["events"] << "price_disclosed"
    when :insurer
      edit(CLIENT, 'JSON.parse(response.body).fetch("reference")', 'body = JSON.parse(response.body)
    body = body.fetch("policy") if bike.location&.name == "Harbor"
    body.fetch("reference")')
      edit(CALLER, '{"reference":"CALLER"}', '{"policy":{"reference":"CALLER"}}')
    when :retire
      edit("shared/app/models/bike.rb", "location&.insurance_required? || false",
           'location&.name != "Harbor" && (location&.insurance_required? || false)')
      @terms["policy"] = nil
    end
  end

  def repair_manual(name)
    case name
    when :tax
      edit("#{MANUAL}/quote_lines.yml", "amount_cents: 3600", "amount_cents: 3300
tax:
  quote: weekend
  kind: tax
  amount_cents: 300")
    when :provider
      edit("#{MANUAL}/payments.yml", "provider: legacy", "provider: modern")
    when :disclosure
      File.open("#{MANUAL}/rental_events.yml", "a") { |io| io.puts "notice:\n  rental: weekend\n  kind: price_disclosed" }
    when :retire
      File.delete("#{MANUAL}/policies.yml")
    end
  end
end
