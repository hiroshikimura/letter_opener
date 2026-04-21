# Storage Adapters

Letter Opener now supports multiple storage backends for email messages. You can choose between file system, database, or Redis storage depending on your needs.

## Configuration

Configure the storage adapter in your initializer or configuration file:

```rb
LetterOpener.configure do |config|
  # Choose your storage adapter
  config.storage_adapter = :file_system  # Default
  # config.storage_adapter = :database
  # config.storage_adapter = :redis

  # Adapter-specific options
  config.storage_adapter_options = {}
end
```

## File System Adapter (Default)

Stores emails as HTML files on the file system. This is the original storage method.

### Configuration

```rb
LetterOpener.configure do |config|
  config.storage_adapter = :file_system
  config.location = Rails.root.join('tmp', 'letter_opener')
end
```

### Features
- Simple and straightforward
- No additional dependencies
- Files are easily accessible
- Browser preview works out of the box

## Database Adapter

Stores emails in a relational database using ActiveRecord.

### Setup

1. Add activerecord to your Gemfile:

```rb
gem 'activerecord'
# Also add your database adapter (sqlite3, mysql2, pg, etc.)
gem 'sqlite3'  # or 'mysql2', 'pg', etc.
```

2. Generate and run the migration:

```bash
rails generate letter_opener:install
rails db:migrate
```

3. Configure the adapter:

```rb
LetterOpener.configure do |config|
  config.storage_adapter = :database
  # ActiveRecord connection will be used automatically
end
```

### Features
- Persistent storage in database
- Easy querying and management
- Supports attachments
- Works with any ActiveRecord-supported database

### Models

The database adapter creates the following tables:
- `letter_opener_messages` - Stores email messages
- `letter_opener_attachments` - Stores email attachments

## Redis Adapter

Stores emails in Redis for fast, temporary storage.

### Setup

1. Add redis to your Gemfile:

```rb
gem 'redis', '~> 5.0'
```

2. Configure the adapter:

```rb
LetterOpener.configure do |config|
  config.storage_adapter = :redis
  config.storage_adapter_options = {
    redis: { url: 'redis://localhost:6379/0' },
    namespace: 'letter_opener',  # Optional, defaults to 'letter_opener'
    ttl: 3600  # Optional TTL in seconds
  }
end
```

### Features
- Fast in-memory storage
- Optional TTL for automatic cleanup
- Suitable for development/testing environments
- Namespace support for multiple apps

### Redis Keys Structure

```
letter_opener:messages:{message_id} - Hash containing message data
letter_opener:messages:{message_id}:attachments - Set of attachment filenames
letter_opener:messages:{message_id}:attachments:{filename} - Attachment content
letter_opener:messages:index - Sorted set of message IDs by timestamp
```

## Using Docker Compose for Development

A `compose.yml` file is provided for running Redis and database services:

```bash
# Start all services
docker compose up -d

# Start only Redis
docker compose up -d redis

# Start only PostgreSQL
docker compose up -d postgres

# Start only MySQL
docker compose up -d mysql

# Stop all services
docker compose down
```

### Connection Strings

- Redis: `redis://localhost:6379/0`
- PostgreSQL: `postgres://letter_opener:letter_opener_dev@localhost:5432/letter_opener_development`
- MySQL: `mysql2://letter_opener:letter_opener_dev@localhost:3306/letter_opener_development`

## Storage Adapter API

All storage adapters implement the following interface:

```rb
# Save a message
adapter.save_message(message_id, {
  rich_html: '<html>...</html>',
  plain_html: 'plain text...',
  metadata: { subject: '...', from: '...', to: '...' }
})

# Save an attachment
adapter.save_attachment(message_id, 'filename.pdf', binary_content)

# Retrieve a message
message_data = adapter.get_message(message_id)

# Retrieve an attachment
content = adapter.get_attachment(message_id, 'filename.pdf')

# List all messages
messages = adapter.list_messages

# Get message location/path
path = adapter.message_location(message_id, 'rich')  # or 'plain'

# Delete a message
adapter.delete_message(message_id)
```

## Custom Storage Adapters

You can create custom storage adapters by subclassing `LetterOpener::StorageAdapter` and implementing the required methods:

```rb
class MyCustomAdapter < LetterOpener::StorageAdapter
  def save_message(id, data)
    # Your implementation
  end

  def save_attachment(message_id, filename, content)
    # Your implementation
  end

  def get_message(id)
    # Your implementation
  end

  def get_attachment(message_id, filename)
    # Your implementation
  end

  def list_messages
    # Your implementation
  end

  def message_location(id, type)
    # Your implementation
  end

  def delete_message(id)
    # Your implementation
  end
end
```

Then configure it:

```rb
LetterOpener.configure do |config|
  config.storage_adapter_options[:custom_adapter] = MyCustomAdapter.new(options)
end
```

## Backwards Compatibility

The original file system-based configuration still works:

```rb
LetterOpener.configure do |config|
  config.location = Rails.root.join('tmp', 'letter_opener')
end

# Or when initializing the delivery method
Mail.defaults do
  delivery_method LetterOpener::DeliveryMethod, location: '/path/to/letters'
end
```

This will automatically use the FileSystem adapter internally.
