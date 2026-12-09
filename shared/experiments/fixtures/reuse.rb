require_relative "support"

# The admin connection survives replacement of a worker database.
config = ActiveRecord::Base.connection_db_config.configuration_hash
admin = PG.connect(host: ENV.fetch("PGHOST"), user: ENV.fetch("PGUSER"), dbname: "postgres")
[100, 500, 1000, 5000].each do |rows|
  Dir.mktmpdir do |tmp|
    old, current = %w[old current].map { |sub| Pathname(tmp).join(sub).tap(&:mkdir) }
    riders = (1..rows).to_h { |id| ["rider_#{id}", { "id" => id, "name" => "Rider #{id}" }] }
    [old, current].each { |path| path.join("riders.yml").write(YAML.dump(riders)) }
    old.join("corporate_accounts.yml").write("hotel:\n  id: 42\n  name: Hotel\n")

    3.times do |round|
      [:clean, :tracked].rotate(round).each do |mode|
        name = "bikes_fixture_trial_#{SecureRandom.hex(8)}"
        connect = -> { ActiveRecord::Base.establish_connection(config.merge(database: name)) }
        begin
          admin.exec("CREATE DATABASE #{name}")
          connect.call
          create_schema
          FixtureInventory.new(old).load_tracked
          CorporateAccount.create!(name: "Independent")
          measure(experiment: :reuse, rows:, mode:, round: round + 1) do
            if mode == :clean
              ActiveRecord::Base.connection_pool.disconnect!
              admin.exec("DROP DATABASE #{name}")
              admin.exec("CREATE DATABASE #{name}")
              connect.call
              create_schema
              FixtureInventory.new(current).load_plain
            else
              FixtureInventory.new(current).load_tracked
            end
          end
          expected = mode == :tracked ? ["Independent"] : []
          raise "Unexpected retirement" unless CorporateAccount.pluck(:name) == expected && Rider.count == rows
        ensure
          ActiveRecord::Base.connection_pool.disconnect!
          admin.exec("DROP DATABASE IF EXISTS #{name}")
          ActiveRecord::Base.establish_connection(config)
        end
      end
    end
  end
end
admin.close
