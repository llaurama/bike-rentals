module Pickup
  module Payload
    def self.integer(value)
      raise InvalidInput unless value.is_a?(Integer)
      value
    end

    def self.extras(body)
      return KeepExtras.new unless body.key?("extras")

      items = body.fetch("extras")
      raise InvalidInput unless items.is_a?(Array)
      ReplaceExtras.new(items.map do |row|
        raise InvalidInput unless row.is_a?(Hash) && row["kind"].is_a?(String)
        id = integer(row.fetch("id")) if row.key?("id")
        Extra.new(id:, kind: row.fetch("kind"), quantity: integer(row.fetch("quantity")))
      end)
    end
  end
end
