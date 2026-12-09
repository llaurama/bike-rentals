class ReadRiders < ActiveSupport::TestCase
  def test_guest_list_starts_empty
    refute Rider.exists?(name: "Tour guest"), "guest from an earlier test"
  end
end
