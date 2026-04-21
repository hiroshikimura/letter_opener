require "fileutils"
require "json"

module LetterOpener
  module StorageAdapters
    # FileSystem storage adapter - stores messages as HTML files on disk
    # This is the original storage method used by letter_opener
    class FileSystem < StorageAdapter
      def initialize(options = {})
        super
        @base_location = options[:location] || LetterOpener.configuration.location
        raise ArgumentError, "location option is required for FileSystem adapter" unless @base_location
      end

      def save_message(id, data)
        location = message_directory(id)
        FileUtils.mkdir_p(location)

        # Save rich (HTML) version if present
        if data[:rich_html]
          File.open(File.join(location, "rich.html"), 'w') do |f|
            f.write(data[:rich_html])
          end
        end

        # Save plain version if present
        if data[:plain_html]
          File.open(File.join(location, "plain.html"), 'w') do |f|
            f.write(data[:plain_html])
          end
        end

        # Save metadata if present
        if data[:metadata]
          File.open(File.join(location, "metadata.json"), 'w') do |f|
            f.write(data[:metadata].to_json)
          end
        end
      end

      def save_attachment(message_id, filename, content)
        location = message_directory(message_id)
        attachments_dir = File.join(location, 'attachments')
        FileUtils.mkdir_p(attachments_dir)

        path = File.join(attachments_dir, filename)
        File.open(path, 'wb') { |f| f.write(content) }

        attachment_path(filename)
      end

      def get_message(id)
        location = message_directory(id)
        return nil unless Dir.exist?(location)

        data = {}

        rich_path = File.join(location, "rich.html")
        data[:rich_html] = File.read(rich_path) if File.exist?(rich_path)

        plain_path = File.join(location, "plain.html")
        data[:plain_html] = File.read(plain_path) if File.exist?(plain_path)

        data
      end

      def get_attachment(message_id, filename)
        path = File.join(message_directory(message_id), 'attachments', filename)
        File.exist?(path) ? File.read(path) : nil
      end

      def list_messages
        return [] unless Dir.exist?(@base_location)

        Dir.glob(File.join(@base_location, "*")).select { |f| File.directory?(f) }.map do |dir|
          id = File.basename(dir)
          { id: id, location: dir }
        end.sort_by { |m| m[:id] }.reverse
      end

      def message_location(id, type = 'rich')
        File.join(message_directory(id), "#{type}.html")
      end

      def delete_message(id)
        location = message_directory(id)
        if Dir.exist?(location)
          FileUtils.rm_rf(location)
          true
        else
          false
        end
      end

      private

      def message_directory(id)
        File.join(@base_location, id)
      end
    end
  end
end
