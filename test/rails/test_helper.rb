# Boots Radiant, from the radiant gem, with this extension and the reader
# loaded, on an empty database in a temporary folder.
require "tmpdir"
require "fileutils"
ENV["RAILS_ENV"] = "test"
database_dir = Dir.mktmpdir("radiant_mailer_test")
at_exit { FileUtils.remove_entry(database_dir) }
ENV["DATABASE_URL"] = "sqlite3:#{database_dir}/test.sqlite3"

radiant = Gem.loaded_specs.fetch("radiant").full_gem_path
require File.join(radiant, "config/environment")

# Radiant's tables, then each extension's (see the reader's test helper).
ActiveRecord.maintain_test_schema = false
ActiveRecord::Schema.verbose = false
ActiveRecord::Migration.verbose = false
load File.join(radiant, "db/schema.rb")
schema_migrations = ActiveRecord::SchemaMigration.new(ActiveRecord::Base.connection_pool)
[RadiantReader::Engine].each do |engine|
  migrations = ActiveRecord::MigrationContext.new(engine.root.join("db/migrate").to_s)
  migrations.migrations.each { schema_migrations.delete_version(_1.version.to_s) }
  migrations.migrate
end

require "rails/test_help"

# Radiant keeps its settings in the cache, and a file in its own tmp folder
# to say when they change. Test runs at the same time would share both, and
# read each other's settings.
Rails.cache = ActiveSupport::Cache::MemoryStore.new
Radiant::Config.define_singleton_method(:cache_path) { database_dir }
ActiveSupport::TestCase.setup { Radiant::Config.initialize_cache }
