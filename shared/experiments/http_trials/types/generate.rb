require "yaml"
require "fileutils"

api = YAML.safe_load_file(ARGV.fetch(0))
schema = api.fetch("paths").fetch("/coverage/{code}").fetch("get").fetch("responses").
  fetch("200").fetch("content").fetch("application/json").fetch("schema")
abort "This caller requires the deductible key" unless schema.fetch("required").include?("deductible_cents")
types = { "integer" => "Integer", "null" => "nil" }
type = Array(schema.fetch("properties").fetch("deductible_cents").fetch("type")).map { |name| types.fetch(name) }.join(" | ")
FileUtils.mkdir_p("sig")
File.write("sig/insurance.rbs", <<~RBS)
  class Coverage
    def initialize: (#{type}) -> void
    attr_reader deductible_cents: #{type}
  end

  class DeductibleLabel
    def self.text: (Coverage) -> String
  end
RBS
