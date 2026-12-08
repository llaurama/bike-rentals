return unless Rails.env.development?

Bike.find_or_create_by!(code: "T-7") { |bike| bike.daily_cents = 1800 }
Rider.find_or_create_by!(name: "Jo")
