class ApplicationService
  def self.call(...) = new(...).call
  private_class_method :new

  private

  def success(value) = ServiceResult.success(value)
  def failure(code, *messages) = ServiceResult.failure(code, *messages)
end
