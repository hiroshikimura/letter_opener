require "cgi"
require "erb"
require "fileutils"
require "uri"

module LetterOpener
  class Message
    attr_reader :mail, :storage_adapter

    def self.rendered_messages(mail, options = {})
      # For backwards compatibility: if no location or message_id provided,
      # use default location and generate a temporary message_id
      if !options[:location] && !options[:message_id]
        default_location = LetterOpener.configuration.location
        if default_location
          require 'digest/sha1'
          temp_message_id = "#{Time.now.to_f.to_s.tr('.', '_')}_#{Digest::SHA1.hexdigest(mail.to_s)[0..6]}"
          options = options.merge(location: File.join(default_location, temp_message_id))
        end
      end

      messages = []
      messages << new(mail, options.merge(part: mail.html_part)) if mail.html_part
      messages << new(mail, options.merge(part: mail.text_part)) if mail.text_part
      messages << new(mail, options) if messages.empty?
      messages.each(&:render)
      messages.sort
    end

    ERROR_MSG = '%s or default configuration must be given'.freeze

    def initialize(mail, options = {})
      @mail = mail
      @part = options[:part]
      @template = options[:message_template] || LetterOpener.configuration.message_template

      # Support legacy location parameter for backwards compatibility
      if options[:location] && !options[:message_id]
        # Legacy mode: extract message_id from location path
        @location = options[:location]
        @message_id = File.basename(@location)
        # Create FileSystem adapter for backwards compatibility
        @storage_adapter = LetterOpener::StorageAdapters::FileSystem.new(
          location: File.dirname(@location)
        )
      else
        @message_id = options[:message_id]
        @storage_adapter = options[:storage_adapter] || LetterOpener.configuration.storage_adapter_instance
        @location = nil
      end

      @attachments = []
      @processed_attachments = {}

      raise ArgumentError, ERROR_MSG % 'options[:message_id] or options[:location]' unless @message_id
      raise ArgumentError, ERROR_MSG % 'options[:storage_adapter]' unless @storage_adapter
      raise ArgumentError, ERROR_MSG % 'options[:message_template]' unless @template
    end

    def render
      # Process attachments first
      if mail.attachments.any?
        mail.attachments.each do |attachment|
          filename = attachment_filename(attachment)

          # Save attachment using storage adapter (only once)
          unless @processed_attachments[filename]
            attachment_path = @storage_adapter.save_attachment(
              @message_id,
              filename,
              attachment.body.raw_source
            )
            @processed_attachments[filename] = true
          end

          @attachments << [attachment.filename, "attachments/#{filename}"]
        end
      end

      # Render HTML content
      html_content = ERB.new(template).result(binding)

      # Store message based on type
      if type == "rich"
        @storage_adapter.save_message(@message_id, { rich_html: html_content })
      else
        @storage_adapter.save_message(@message_id, { plain_html: html_content })
      end

      # Set location on mail object for backwards compatibility
      mail["location_#{type}"] = filepath
    end

    def template
      File.read(File.expand_path("../templates/#{@template}.html.erb", __FILE__))
    end

    def filepath
      @storage_adapter.message_location(@message_id, type)
    end

    def content_type
      @part && @part.content_type || @mail.content_type
    end

    def body
      @body ||= begin
        body = (@part || @mail).decoded

        mail.attachments.each do |attachment|
          body.gsub!(attachment.url, "attachments/#{attachment_filename(attachment)}")
        end

        body
      end
    end

    def from
      @from ||= Array(@mail['from']).join(", ")
    end

    def sender
      @sender ||= Array(@mail['sender']).join(", ")
    end

    def subject
      @subject ||= @mail.subject
    end

    def to
      @to ||= Array(@mail['to']).join(", ")
    end

    def cc
      @cc ||= Array(@mail['cc']).join(", ")
    end

    def bcc
      @bcc ||= Array(@mail['bcc']).join(", ")
    end

    def reply_to
      @reply_to ||= Array(@mail['reply-to']).join(", ")
    end

    def type
      content_type =~ /html/ ? "rich" : "plain"
    end

    def encoding
      body.respond_to?(:encoding) ? body.encoding : "utf-8"
    end

    def auto_link(text)
      text.gsub(URI::Parser.new.make_regexp(%W[https http])) do |link|
        "<a href=\"#{ link }\">#{ link }</a>"
      end
    end

    def h(content)
      CGI.escapeHTML(content)
    end

    def attachment_filename(attachment)
      # Copied from https://github.com/rails/rails/blob/6bfc637659248df5d6719a86d2981b52662d9b50/activestorage/app/models/active_storage/filename.rb#L57
      attachment.filename.encode(
        Encoding::UTF_8, invalid: :replace, undef: :replace, replace: "�").strip.tr("\u{202E}%$|:;/\t\r\n\\", "-"
      )
    end

    def <=>(other)
      order = %w[rich plain]
      order.index(type) <=> order.index(other.type)
    end
  end
end
