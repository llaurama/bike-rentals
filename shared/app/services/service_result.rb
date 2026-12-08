ServiceResult = Data.define(:value, :code, :errors) do
  def self.success(value) = new(value:, code: nil, errors: [].freeze)
  def self.failure(code, *messages) = new(value: nil, code:, errors: messages.map(&:freeze).freeze)

  def success? = code.nil?
  def failure? = !success?
end
