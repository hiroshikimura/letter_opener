module LetterOpener
  class Configuration
    attr_accessor :location, :message_template, :file_uri_scheme, :storage_adapter, :storage_adapter_options

    def initialize
      @location = Rails.root.join('tmp', 'letter_opener') if defined?(Rails) && Rails.respond_to?(:root) && Rails.root
      @message_template = 'default'
      @file_uri_scheme = nil
      @storage_adapter = :file_system # Default to file system storage
      @storage_adapter_options = {}
    end

    # Get the storage adapter instance
    def storage_adapter_instance
      @storage_adapter_instance ||= build_storage_adapter
    end

    private

    def build_storage_adapter
      adapter_class = case @storage_adapter.to_sym
      when :file_system
        require "letter_opener/storage_adapters/file_system"
        LetterOpener::StorageAdapters::FileSystem
      when :database
        require "letter_opener/storage_adapters/database"
        LetterOpener::StorageAdapters::Database
      when :redis
        require "letter_opener/storage_adapters/redis"
        LetterOpener::StorageAdapters::Redis
      else
        raise ArgumentError, "Unknown storage adapter: #{@storage_adapter}"
      end

      options = @storage_adapter_options.dup
      options[:location] ||= @location if @storage_adapter == :file_system

      adapter_class.new(options)
    end
  end
end
