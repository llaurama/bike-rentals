class WriteRider < ActiveSupport::TestCase
  def test_register_rider
    rider = Rider.create!(name: "Tour guest")
    assert Rider.exists?(rider.id)
  end
end
