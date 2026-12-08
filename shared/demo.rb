abort "Use development" unless Rails.env.development?
app = ActionDispatch::Integration::Session.new(Rails.application)
app.host! "localhost"
bike = Bike.find_by!(code: "T-7")
rider = Rider.find_by!(name: "Jo")
app.post "/rentals", params: { bike_id: bike.id, rider_id: rider.id, days: 2 }, as: :json
abort app.response.body unless app.response.status == 201
receipt = app.response.parsed_body
puts receipt.to_json
app.post "/rentals/#{receipt.fetch("id")}/close"
abort app.response.body unless app.response.status == 200
puts app.response.body
