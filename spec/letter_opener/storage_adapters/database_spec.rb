require 'spec_helper'
require 'letter_opener/storage_adapters/database'
require 'active_record'

RSpec.describe LetterOpener::StorageAdapters::Database do
  let(:adapter) { described_class.new }
  let(:message_id) { "test_message_#{Time.now.to_i}" }

  before do
    # Skip these tests if ActiveRecord is not available
    begin
      require 'active_record'

      # Setup in-memory SQLite database
      ActiveRecord::Base.establish_connection(
        adapter: 'sqlite3',
        database: ':memory:'
      )

      # Create tables
      ActiveRecord::Schema.define do
        create_table :letter_opener_messages, force: true do |t|
          t.string :message_id, null: false
          t.text :rich_html
          t.text :plain_html
          t.text :metadata
          t.timestamps
        end

        create_table :letter_opener_attachments, force: true do |t|
          t.references :letter_opener_message, null: false, foreign_key: { to_table: :letter_opener_messages }
          t.string :filename, null: false
          t.binary :content
          t.timestamps
        end

        add_index :letter_opener_messages, :message_id, unique: true
        add_index :letter_opener_attachments, [:letter_opener_message_id, :filename],
                  unique: true, name: 'index_letter_opener_attachments_on_message_and_filename'
      end
    rescue LoadError => e
      skip "ActiveRecord not available: #{e.message}"
    end
  end

  after do
    # Clean up
    begin
      LetterOpener::StorageAdapters::Database::Message.delete_all
      LetterOpener::StorageAdapters::Database::Attachment.delete_all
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

    it 'raises error when message does not exist' do
      expect {
        adapter.save_attachment('non_existent', 'test.txt', 'content')
      }.to raise_error(ArgumentError, /not found/)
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

    it 'returns nil when message does not exist' do
      expect(adapter.get_attachment('non_existent', 'test.txt')).to be_nil
    end
  end

  describe '#list_messages' do
    it 'returns list of messages sorted by created_at' do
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
    it 'returns database URI for message' do
      location = adapter.message_location(message_id, 'rich')
      expect(location).to include('database://')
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
end
