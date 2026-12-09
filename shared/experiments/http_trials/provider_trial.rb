require "net/http"
require "socket"
require "rack/mock"
require "vcr"
require "webmock"
require_relative "contract"
require_relative "../../app/services/insurance_client"

PATH = "/coverage/DOCK-5"
BIKE = Struct.new(:code).new("DOCK-5")
BASE = { "reference" => "COVER-536", "currency" => "USD", "deductible_cents" => 5000 }.freeze

def advertised_contract(change)
  doc = YAML.safe_load_file(CoverageContract::SPEC)
  paths = doc.fetch("paths")
  schema = paths.values.first.fetch("get").fetch("responses").fetch("200").
    fetch("content").fetch("application/json").fetch("schema")
  schema.fetch("properties")["currency"] = { "enum" => change == :enum ? %w[USD CAD] : %w[USD] }
  if change == :missing
    schema.fetch("properties").delete("deductible_cents")
    schema.fetch("required").delete("deductible_cents")
  elsif change == :route
    paths["/v2/coverage/{code}"] = paths.delete("/coverage/{code}")
  end
  doc
end

def provider_reply(change, verb, path)
  return [404, {}] unless verb == "GET" && path == (change == :route ? "/v2#{PATH}" : PATH)
  case change
  when :missing then [200, BASE.except("deductible_cents")]
  when :enum then [200, BASE.merge("currency" => "CAD")]
  when :amount then [200, BASE.merge("deductible_cents" => 7500)]
  when :error then [503, {}]
  when :timeout
    sleep 0.4
    [200, BASE]
  else [200, BASE]
  end
end

# One real GET per trial through a loopback listener on an ephemeral port.
def live_exchange(change)
  TCPServer.open("127.0.0.1", 0) do |server|
    port = server.local_address.ip_port
    thread = Thread.new do
      peer = server.accept
      begin
        verb, path = peer.gets.split.first(2)
        while (line = peer.gets) && line != "\r\n"
        end
        status, payload = provider_reply(change, verb, path)
        body = JSON.generate(payload)
        peer.write("HTTP/1.1 #{status} Reply\r\nContent-Type: application/json\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
      rescue Errno::EPIPE, Errno::ECONNRESET
        raise unless change == :timeout
      ensure
        peer.close
      end
    end
    begin
      Net::HTTP.start("127.0.0.1", port, nil, read_timeout: 0.15, max_retries: 0) { |http| http.get(PATH) }
    rescue Net::ReadTimeout
      nil
    ensure
      thread.value
    end
  end
end

VCR.configure do |config|
  config.cassette_library_dir = File.expand_path("../../test/cassettes", __dir__)
  config.hook_into :webmock
  config.ignore_localhost = true
  config.allow_http_connections_when_no_cassette = true
end
pinned = CoverageContract.new(advertised_contract(:baseline))

fake = Rack::MockRequest.new(lambda do |env|
  if env.fetch("REQUEST_METHOD") == "GET" && env.fetch("PATH_INFO") == PATH
    [200, { "content-type" => "application/json" }, [JSON.generate(BASE)]]
  else
    [404, {}, [""]]
  end
end)

# Each row expects [spec changed, live reference accepted, live body valid, known business state matched].
cases = {
  baseline: [false, true, true, true], missing: [true, true, false, false],
  enum: [true, true, false, false], route: [true, false, false, false],
  amount: [false, true, true, false], timeout: [false, false, false, false],
  error: [false, false, false, false]
}
cases.each do |change, expected|
  replay = VCR.use_cassette("coverage", record: :none) { InsuranceClient.reference(BIKE) }
  fake_reply = fake.get(PATH)
  raise "Offline control failed" unless replay == BASE.fetch("reference") &&
    fake_reply.ok? && JSON.parse(fake_reply.body) == BASE

  doc_changed = pinned.document != advertised_contract(change)
  reply = live_exchange(change)
  accepted = reply&.code == "200" && JSON.parse(reply.body)["reference"] == BASE.fetch("reference")
  valid = !reply.nil? && pinned.inspect_exchange("get", PATH, reply.code, reply["Content-Type"], reply.body).empty?
  # The consumer knows the quoted terms for this specific booked bike.
  matched = accepted && JSON.parse(reply.body).values_at("currency", "deductible_cents") == ["USD", 5000]
  raise "Unexpected outcome for #{change}" unless [doc_changed, accepted, valid, matched] == expected
  puts JSON.generate(change:, replay: true, fake: true, doc_changed:, status: reply&.code || "timeout",
                     reference_matches: accepted, valid:, consumer_expectation: matched)
end
