require "yaml"
require "json"
require "json_schemer"
require "uri"

class CoverageContract
  SPEC = File.expand_path("../insurance/openapi.yml", __dir__)
  attr_reader :document

  def initialize(document = YAML.safe_load_file(SPEC))
    @document = document
  end

  def inspect_exchange(method, path, status, media, body)
    # This lab declares a single path parameter and no query or request body.
    template, operations = document.fetch("paths").find do |key, _|
      regex = Regexp.escape(key).sub(Regexp.escape("{code}"), "[^/]+")
      /\A#{regex}\z/.match?(path)
    end
    return ["unknown path"] unless template
    operation = operations[method.downcase]
    return ["unknown method"] unless operation
    response = operation.fetch("responses")[status.to_s]
    return ["undocumented status #{status}"] unless response
    return [] unless response.key?("content")
    definition = response.fetch("content")[media.to_s.split(";").first]
    return ["undocumented media type"] unless definition

    errors = JSONSchemer.schema(definition.fetch("schema")).validate(JSON.parse(body))
    errors.map { |err| [err.fetch("data_pointer"), err.fetch("type")].join(" ") }.uniq
  rescue JSON::ParserError
    ["invalid JSON"]
  end

  def self.cassette(path)
    YAML.safe_load_file(path).fetch("http_interactions").map do |entry|
      req, res = entry.values_at("request", "response")
      [req.fetch("method"), URI(req.fetch("uri")).path, res.fetch("status").fetch("code"),
       res.fetch("headers").fetch("Content-Type", []).first, res.fetch("body").fetch("string")]
    end
  end
end

if $PROGRAM_NAME == __FILE__
  contract = CoverageContract.new
  failures = CoverageContract.cassette(ARGV.fetch(0)).filter_map do |args|
    errors = contract.inspect_exchange(*args)
    [args[1], errors] unless errors.empty?
  end
  puts JSON.pretty_generate(failures)
  exit(failures.empty? ? 0 : 1)
end
