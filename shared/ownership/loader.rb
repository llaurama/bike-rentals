require "active_record/fixtures"

# Each directory represents one complete checkout of the lab's flat fixture set.
class FixtureInventory
  class Conflict < StandardError; end

  def initialize(directory)
    @directory = directory
    @tables = directory.glob("*.yml").map { |path| path.basename(".yml").to_s }.sort
    @db = ApplicationRecord.connection
    raise "Expected a disposable schema" unless Rails.env.test? && @db.current_schema == @db.schema_search_path &&
      @db.schema_search_path.match?(/\Aownership_[0-9a-f]{16}\z/)
    allowed = @db.tables - %w[schema_migrations ar_internal_metadata fixture_rows]
    raise "Missing fixture inventory" if @tables.empty?
    raise "Unknown fixture table" unless (@tables - allowed).empty?
  end

  def load_plain
    ActiveRecord::FixtureSet.reset_cache
    sets = ActiveRecord::FixtureSet.create_fixtures(@directory.to_s, @tables)
    raise "Unexpected table mapping" unless sets.map(&:table_name).sort == @tables
  end

  def load_tracked
    @db.transaction do
      @db.execute(<<~SQL)
        CREATE TABLE IF NOT EXISTS fixture_rows (
          source text NOT NULL, row_id bigint NOT NULL, version text NOT NULL,
          PRIMARY KEY (source, row_id)
        )
      SQL
      previous = @db.select_values("SELECT DISTINCT source FROM fixture_rows")
      (previous - @tables).each { |table| retire(table) }
      @tables.each { |table| check_exclusive(table) }
      load_plain
      @db.execute("DELETE FROM fixture_rows")
      @tables.each do |table|
        @db.execute(<<~SQL)
          INSERT INTO fixture_rows SELECT #{@db.quote(table)}, id, xmin::text FROM #{@db.quote_table_name(table)}
        SQL
      end
    end
  ensure
    ActiveRecord::FixtureSet.reset_cache
  end

  private

  def retire(table)
    name = @db.quote_table_name(table)
    source = @db.quote(table)
    @db.execute(<<~SQL)
      DELETE FROM #{name} t USING fixture_rows f
      WHERE f.source = #{source} AND f.row_id = t.id AND f.version = t.xmin::text
    SQL
    changed = @db.select_value(<<~SQL)
      SELECT 1 FROM #{name} t JOIN fixture_rows f ON f.row_id = t.id WHERE f.source = #{source} LIMIT 1
    SQL
    raise Conflict, "Changed fixture in #{table}" if changed
  end

  # Rails replaces every row in each table it loads.
  def check_exclusive(table)
    unknown = @db.select_value(<<~SQL)
      SELECT 1 FROM #{@db.quote_table_name(table)} t WHERE NOT EXISTS (
        SELECT 1 FROM fixture_rows f WHERE f.source = #{@db.quote(table)}
          AND f.row_id = t.id AND f.version = t.xmin::text
      ) LIMIT 1
    SQL
    raise Conflict, "Untracked or changed row in #{table}" if unknown
  end
end
