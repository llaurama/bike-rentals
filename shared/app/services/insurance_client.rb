require "net/http"

class InsuranceClient
  def self.reference(bike)
    response = approved_response(bike)
    return unless response

    JSON.parse(response.body).fetch("reference")
  end

  def self.approved_response(bike)
    code = URI.encode_www_form_component(bike.code)
    uri = URI("https://insurance.example.test/coverage/#{code}")
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 2, read_timeout: 3) do |http|
      http.get(uri.request_uri)
    end
    return if response.code == "403"

    response.value
    response
  end
end
