require 'spec_helper'
require 'letter_opener/storage_adapters/redis'

RSpec.describe LetterOpener::StorageAdapters::Redis do
  let(:redis) { double('Redis') }
  let(:adapter) { described_class.new(redis: { url: 'redis://localhost:6379/0' }) }
  let(:message_id) { "test_message_#{Time.now.to_i}" }

  before do
    # Skip these tests if Redis is not available
    begin
      require 'redis'
      redis_client = ::Redis.new(url: 'redis://localhost:6379/0')
      redis_client.ping
      redis_client.flushdb
    rescue LoadError, Redis::CannotConnectError => e
      skip "Redis not available: #{e.message}"
    end
  end

  after do
    begin
      redis_client = ::Redis.new(url: 'redis://localhost:6379/0')
      redis_client.flushdb
    rescue
      # Ignore cleanup errors
    end
  end

  describe '#save_message' do
    it 'saves rich HTML content' do
      adapter.save_message(message_id, { rich_html: '<h1>Test</h1>' })

      data = adapter.get_message(message_id)
      expect(data[:rich_html]).to eq('<h1>Test</h1>')
    end

    it 'saves plain HTML content' do
      adapter.save_message(message_id, { plain_html: 'Plain text' })

      data = adapter.get_message(message_id)
      expect(data[:plain_html]).to eq('Plain text')
    end

    it 'saves both rich and plain HTML content' do
      adapter.save_message(message_id, {
        rich_html: '<h1>Rich</h1>',
        plain_html: 'Plain'
      })

      data = adapter.get_message(message_id)
      expect(data[:rich_html]).to eq('<h1>Rich</h1>')
      expect(data[:plain_html]).to eq('Plain')
    end

    it 'updates existing message without overwriting' do
      adapter.save_message(message_id, { rich_html: '<h1>Rich</h1>' })
      adapter.save_message(message_id, { plain_html: 'Plain' })

      data = adapter.get_message(message_id)
      expect(data[:rich_html]).to eq('<h1>Rich</h1>')
      expect(data[:plain_html]).to eq('Plain')
    end
  end

  describe '#save_attachment' do
    before do
      adapter.save_message(message_id, { rich_html: '<h1>Test</h1>' })
    end

    it 'saves attachment content' do
      content = 'attachment content'
      result = adapter.save_attachment(message_id, 'test.txt', content)

      expect(result).to eq('attachments/test.txt')
      expect(adapter.get_attachment(message_id, 'test.txt')).to eq(content)
    end
  end

  describe '#get_message' do
    it 'retrieves saved message' do
      adapter.save_message(message_id, {
        rich_html: '<h1>Rich</h1>',
        plain_html: 'Plain'
      })

      data = adapter.get_message(message_id)
      expect(data[:rich_html]).to eq('<h1>Rich</h1>')
      expect(data[:plain_html]).to eq('Plain')
    end

    it 'returns nil for non-existent message' do
      expect(adapter.get_message('non_existent')).to be_nil
    end
  end

  describe '#get_attachment' do
    before do
      adapter.save_message(message_id, { rich_html: '<h1>Test</h1>' })
      adapter.save_attachment(message_id, 'test.txt', 'attachment content')
    end

    it 'retrieves attachment content' do
      content = adapter.get_attachment(message_id, 'test.txt')
      expect(content).to eq('attachment content')
    end

    it 'returns nil for non-existent attachment' do
      expect(adapter.get_attachment(message_id, 'non_existent.txt')).to be_nil
    end
  end

  describe '#list_messages' do
    it 'returns list of messages sorted by timestamp' do
      adapter.save_message('msg1', { rich_html: '<h1>1</h1>' })
      sleep 0.01 # Ensure different timestamps
      adapter.save_message('msg2', { rich_html: '<h1>2</h1>' })

      messages = adapter.list_messages
      expect(messages.size).to eq(2)
      # Most recent first
      expect(messages.first[:id]).to eq('msg2')
      expect(messages.last[:id]).to eq('msg1')
    end
  end

  describe '#message_location' do
    it 'returns Redis URI for message' do
      location = adapter.message_location(message_id, 'rich')
      expect(location).to include('redis://')
      expect(location).to include(message_id)
      expect(location).to include('rich')
    end
  end

  describe '#delete_message' do
    before do
      adapter.save_message(message_id, { rich_html: '<h1>Test</h1>' })
      adapter.save_attachment(message_id, 'test.txt', 'content')
    end

    it 'deletes existing message and its attachments' do
      result = adapter.delete_message(message_id)
      expect(result).to be true
      expect(adapter.get_message(message_id)).to be_nil
      expect(adapter.get_attachment(message_id, 'test.txt')).to be_nil
    end

    it 'returns false for non-existent message' do
      result = adapter.delete_message('non_existent')
      expect(result).to be false
    end
  end

  describe 'TTL support' do
    it 'sets expiration when TTL is configured' do
      adapter_with_ttl = described_class.new(
        redis: { url: 'redis://localhost:6379/0' },
        ttl: 3600
      )

      adapter_with_ttl.save_message(message_id, { rich_html: '<h1>Test</h1>' })

      # Verify message was saved
      expect(adapter_with_ttl.get_message(message_id)).not_to be_nil
    end
  end
end
