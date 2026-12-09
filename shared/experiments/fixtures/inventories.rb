require_relative "support"
require_relative "../../test/rental_rules"

def inventory(dir, ids)
  dir.mkdir
  Rails.root.join("test/fixtures").glob("*.yml").each do |source|
    table = source.basename(".yml").to_s
    template = YAML.safe_load_file(source).values.sole
    keys = table == "locations" ? [1] : ids
    rows = keys.to_h do |id|
      row = template.dup
      row.each_key do |column|
        row[column] = id if (column == "id" || column.end_with?("_id")) && row[column] && column != "location_id"
      end
      row["code"] = "T-#{id}" if table == "bikes"
      row["reference"] = "POL-#{id}" if table == "policies"
      ["row_#{id}", row]
    end
    dir.join(source.basename).write(YAML.dump(rows))
  end
  dir
end

def exercise(ids)
  raise "Wrong reference data" unless Location.count == 1
  ids.each do |id|
    rental = Rental.find(id)
    raise "Broken graph" unless RentalRules.violations(rental).empty? && rental.policy.reference == "POL-#{id}"
  end
end
