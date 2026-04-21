module LetterOpener
  # Base class for storage adapters
  # Subclasses must implement the abstract methods defined here
  class StorageAdapter
    class NotImplementedError < StandardError; end

    attr_reader :options

    def initialize(options = {})
      @options = options
    end

    # Save a message with the given ID and data
    # @param id [String] Unique identifier for the message
    # @param data [Hash] Message data including :html, :metadata, etc.
    # @return [void]
    def save_message(id, data)
      raise NotImplementedError, "#{self.class}#save_message must be implemented"
    end

    # Save an attachment for a message
    # @param message_id [String] Message identifier
    # @param filename [String] Original filename
    # @param content [String] Binary content of the attachment
    # @return [String] Path or identifier for the saved attachment
    def save_attachment(message_id, filename, content)
      raise NotImplementedError, "#{self.class}#save_attachment must be implemented"
    end

    # Get a message by ID
    # @param id [String] Message identifier
    # @return [Hash, nil] Message data or nil if not found
    def get_message(id)
      raise NotImplementedError, "#{self.class}#get_message must be implemented"
    end

    # Get an attachment
    # @param message_id [String] Message identifier
    # @param filename [String] Attachment filename
    # @return [String, nil] Attachment content or nil if not found
    def get_attachment(message_id, filename)
      raise NotImplementedError, "#{self.class}#get_attachment must be implemented"
    end

    # List all messages
    # @return [Array<Hash>] Array of message metadata
    def list_messages
      raise NotImplementedError, "#{self.class}#list_messages must be implemented"
    end

    # Get the location/path for a message (used for file:// URIs)
    # @param id [String] Message identifier
    # @param type [String] Message type ('rich' or 'plain')
    # @return [String] Path or URI to the message
    def message_location(id, type)
      raise NotImplementedError, "#{self.class}#message_location must be implemented"
    end

    # Delete a message and its attachments
    # @param id [String] Message identifier
    # @return [Boolean] true if deleted, false otherwise
    def delete_message(id)
      raise NotImplementedError, "#{self.class}#delete_message must be implemented"
    end

    # Get attachment path relative to message
    # @param filename [String] Attachment filename
    # @return [String] Relative path for the attachment
    def attachment_path(filename)
      "attachments/#{filename}"
    end
  end
end
