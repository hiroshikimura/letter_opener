require "redis"
require "json"

module LetterOpener
  module StorageAdapters
    # Redis storage adapter - stores messages in Redis
    class Redis < StorageAdapter
      def initialize(options = {})
        super
        redis_options = options[:redis] || {}
        @redis = ::Redis.new(redis_options)
        @namespace = options[:namespace] || "letter_opener"
        @ttl = options[:ttl] # Optional TTL in seconds
      end

      def save_message(id, data)
        key = message_key(id)

        # Check if message already exists
        is_new = @redis.hlen(key) == 0

        # Store message data as a hash
        @redis.hset(key, "rich_html", data[:rich_html]) if data[:rich_html]
        @redis.hset(key, "plain_html", data[:plain_html]) if data[:plain_html]
        @redis.hset(key, "metadata", data[:metadata].to_json) if data[:metadata]
        @redis.hset(key, "created_at", Time.now.to_i) if is_new

        # Add to message list (sorted set by timestamp) only if new
        @redis.zadd(messages_index_key, Time.now.to_f, id) if is_new

        # Set expiration if TTL is configured
        @redis.expire(key, @ttl) if @ttl
      end

      def save_attachment(message_id, filename, content)
        key = attachment_key(message_id, filename)
        @redis.set(key, content)

        # Add to attachments list for this message
        @redis.sadd(message_attachments_key(message_id), filename)

        # Set expiration if TTL is configured
        @redis.expire(key, @ttl) if @ttl

        attachment_path(filename)
      end

      def get_message(id)
        key = message_key(id)
        data = @redis.hgetall(key)

        return nil if data.empty?

        {
          rich_html: data["rich_html"],
          plain_html: data["plain_html"],
          metadata: data["metadata"] ? JSON.parse(data["metadata"]) : nil,
          created_at: data["created_at"] ? Time.at(data["created_at"].to_i) : nil
        }
      end

      def get_attachment(message_id, filename)
        key = attachment_key(message_id, filename)
        @redis.get(key)
      end

      def list_messages
        # Get all message IDs from sorted set (newest first)
        message_ids = @redis.zrevrange(messages_index_key, 0, -1)

        message_ids.map do |id|
          key = message_key(id)
          metadata = @redis.hget(key, "metadata")
          created_at = @redis.hget(key, "created_at")

          {
            id: id,
            created_at: created_at ? Time.at(created_at.to_i) : nil,
            metadata: metadata ? JSON.parse(metadata) : nil
          }
        end
      end

      def message_location(id, type = 'rich')
        # For Redis adapter, we can't provide a file:// URI
        # This will be handled differently in the delivery method
        "redis://#{@namespace}/messages/#{id}/#{type}"
      end

      def delete_message(id)
        key = message_key(id)

        # Delete all attachments
        attachments = @redis.smembers(message_attachments_key(id))
        attachments.each do |filename|
          @redis.del(attachment_key(id, filename))
        end

        # Delete attachments list
        @redis.del(message_attachments_key(id))

        # Delete message
        deleted = @redis.del(key)

        # Remove from index
        @redis.zrem(messages_index_key, id)

        deleted > 0
      end

      private

      def message_key(id)
        "#{@namespace}:messages:#{id}"
      end

      def attachment_key(message_id, filename)
        "#{@namespace}:messages:#{message_id}:attachments:#{filename}"
      end

      def message_attachments_key(message_id)
        "#{@namespace}:messages:#{message_id}:attachments"
      end

      def messages_index_key
        "#{@namespace}:messages:index"
      end
    end
  end
end
