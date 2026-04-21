require "rails/generators"
require "rails/generators/migration"

module LetterOpener
  module Generators
    class InstallGenerator < Rails::Generators::Base
      include Rails::Generators::Migration

      source_root File.expand_path("templates", __dir__)
      desc "Generates database migration for LetterOpener database storage adapter"

      def self.next_migration_number(dirname)
        next_migration_number = current_migration_number(dirname) + 1
        ActiveRecord::Migration.next_migration_number(next_migration_number)
      end

      def copy_migration
        migration_template "create_letter_opener_tables.rb",
                           "db/migrate/create_letter_opener_tables.rb"
      end
    end
  end
end
