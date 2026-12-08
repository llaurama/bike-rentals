class Exchange < ApplicationRecord
  belongs_to :rental
  belongs_to :previous_bike, class_name: "Bike"
  belongs_to :replacement_bike, class_name: "Bike"
end
