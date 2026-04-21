require "active_record"
require "json"

module LetterOpener
  module StorageAdapters
    # Database storage adapter - stores messages in a database using ActiveRecord
    class Database < StorageAdapter
      # ActiveRecord models for storing messages and attachments
      class Message < ActiveRecord::Base
        self.table_name = "letter_opener_messages"
        has_many :attachments, class_name: "LetterOpener::StorageAdapters::Database::Attachment", foreign_key: "letter_opener_message_id", dependent: :destroy
      end

      class Attachment < ActiveRecord::Base
        self.table_name = "letter_opener_attachments"
        belongs_to :message, class_name: "LetterOpener::StorageAdapters::Database::Message", foreign_key: "letter_opener_message_id"
      end

      def save_message(id, data)
        message = Message.find_or_initialize_by(message_id: id)
        message.rich_html = data[:rich_html] if data[:rich_html]
        message.plain_html = data[:plain_html] if data[:plain_html]
        message.metadata = data[:metadata].to_json if data[:metadata]
        message.save!
      end

      def save_attachment(message_id, filename, content)
        message = Message.find_by(message_id: message_id)
        raise ArgumentError, "Message #{message_id} not found" unless message

        attachment = message.attachments.find_or_initialize_by(filename: filename)
        attachment.content = content
        attachment.save!

        attachment_path(filename)
      end

      def get_message(id)
        message = Message.find_by(message_id: id)
        return nil unless message

        {
          rich_html: message.rich_html,
          plain_html: message.plain_html,
          metadata: message.metadata ? JSON.parse(message.metadata) : nil
        }
      end

      def get_attachment(message_id, filename)
        message = Message.find_by(message_id: message_id)
        return nil unless message

        attachment = message.attachments.find_by(filename: filename)
        attachment&.content
      end

      def list_messages
        Message.order(created_at: :desc).map do |msg|
          {
            id: msg.message_id,
            created_at: msg.created_at,
            metadata: msg.metadata ? JSON.parse(msg.metadata) : nil
          }
        end
      end

      def message_location(id, type = 'rich')
        # For database adapter, we can't provide a file:// URI
        # This will be handled differently in the delivery method
        "database://letter_opener_messages/#{id}/#{type}"
      end

      def delete_message(id)
        message = Message.find_by(message_id: id)
        if message
          message.destroy
          true
        else
          false
        end
      end
    end
  end
end
