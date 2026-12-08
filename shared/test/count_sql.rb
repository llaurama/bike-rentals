counts = Hash.new(0)
ActiveSupport::Notifications.subscribe("sql.active_record") do |event|
  payload = event.payload
  next if payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])

  payload[:sql].split(";").each do |sql|
    statement = sql.lstrip.split.first
    counts[statement] += 1 if %w[SELECT INSERT UPDATE DELETE].include?(statement)
  end
end
Minitest.after_run { puts "#{Rails.root.basename} SQL statements: #{counts.sort.to_h}" }
