require "digest/sha1"
require "launchy"

module LetterOpener
  class DeliveryMethod
    class InvalidOption < StandardError; end

    attr_accessor :settings

    def initialize(options = {})
      options[:message_template] ||= LetterOpener.configuration.message_template
      options[:location] ||= LetterOpener.configuration.location
      options[:file_uri_scheme] ||= LetterOpener.configuration.file_uri_scheme

      # Check if location is required - for default file_system adapter or legacy mode
      if !options[:storage_adapter] || LetterOpener.configuration.storage_adapter == :file_system
        # Require location for file system adapter (including legacy mode)
        raise InvalidOption, "A location option is required when using the Letter Opener delivery method" if options[:location].nil?
      end

      # Only set storage_adapter if not using legacy location-only mode
      if options[:location] && !options[:storage_adapter]
        # Legacy mode: don't set storage_adapter, let Message handle it
      else
        options[:storage_adapter] ||= LetterOpener.configuration.storage_adapter_instance

        # For backwards compatibility, require location for file system adapter
        if options[:storage_adapter].is_a?(LetterOpener::StorageAdapters::FileSystem) && options[:location].nil?
          raise InvalidOption, "A location option is required when using the Letter Opener delivery method with FileSystem adapter"
        end
      end

      self.settings = options
    end

    def deliver!(mail)
      validate_mail!(mail)
      message_id = "#{Time.now.to_f.to_s.tr('.', '_')}_#{Digest::SHA1.hexdigest(mail.encoded)[0..6]}"

      # Check if using legacy location-only mode
      if settings[:location] && !settings[:storage_adapter]
        # Legacy mode: pass location to Message
        location = File.join(settings[:location], message_id)
        messages = Message.rendered_messages(
          mail,
          location: location,
          message_template: settings[:message_template]
        )
        ::Launchy.open("#{settings[:file_uri_scheme]}#{messages.first.filepath}")
      else
        # New mode: use storage adapter
        messages = Message.rendered_messages(
          mail,
          message_id: message_id,
          storage_adapter: settings[:storage_adapter],
          message_template: settings[:message_template]
        )

        # Open in browser if using FileSystem adapter
        if settings[:storage_adapter].is_a?(LetterOpener::StorageAdapters::FileSystem)
          ::Launchy.open("#{settings[:file_uri_scheme]}#{messages.first.filepath}")
        end
      end
    end

    private

    def validate_mail!(mail)
      if !mail.smtp_envelope_from || mail.smtp_envelope_from.empty?
        raise ArgumentError, "SMTP From address may not be blank"
      end

      if !mail.smtp_envelope_to || mail.smtp_envelope_to.empty?
        raise ArgumentError, "SMTP To address may not be blank"
      end
    end
  end
end
