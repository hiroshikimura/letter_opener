require 'spec_helper'
require 'letter_opener/storage_adapters/file_system'
require 'tmpdir'
require 'fileutils'

RSpec.describe LetterOpener::StorageAdapters::FileSystem do
  let(:location) { Dir.mktmpdir }
  let(:adapter) { described_class.new(location: location) }
  let(:message_id) { "test_message_#{Time.now.to_i}" }

  after do
    FileUtils.rm_rf(location)
  end

  describe '#save_message' do
    it 'saves rich HTML content' do
      adapter.save_message(message_id, { rich_html: '<h1>Test</h1>' })

      rich_file = File.join(location, message_id, 'rich.html')
      expect(File.exist?(rich_file)).to be true
      expect(File.read(rich_file)).to eq('<h1>Test</h1>')
    end

    it 'saves plain HTML content' do
      adapter.save_message(message_id, { plain_html: 'Plain text' })

      plain_file = File.join(location, message_id, 'plain.html')
      expect(File.exist?(plain_file)).to be true
      expect(File.read(plain_file)).to eq('Plain text')
    end

    it 'saves both rich and plain HTML content' do
      adapter.save_message(message_id, {
        rich_html: '<h1>Rich</h1>',
        plain_html: 'Plain'
      })

      rich_file = File.join(location, message_id, 'rich.html')
      plain_file = File.join(location, message_id, 'plain.html')

      expect(File.exist?(rich_file)).to be true
      expect(File.exist?(plain_file)).to be true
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

      attachment_file = File.join(location, message_id, 'attachments', 'test.txt')
      expect(File.exist?(attachment_file)).to be true
      expect(File.read(attachment_file)).to eq(content)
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
    it 'returns list of messages' do
      adapter.save_message('msg1', { rich_html: '<h1>1</h1>' })
      adapter.save_message('msg2', { rich_html: '<h1>2</h1>' })

      messages = adapter.list_messages
      expect(messages.size).to eq(2)
      expect(messages.map { |m| m[:id] }).to include('msg1', 'msg2')
    end
  end

  describe '#message_location' do
    it 'returns path to message' do
      location_path = adapter.message_location(message_id, 'rich')
      expected = File.join(location, message_id, 'rich.html')
      expect(location_path).to eq(expected)
    end
  end

  describe '#delete_message' do
    before do
      adapter.save_message(message_id, { rich_html: '<h1>Test</h1>' })
    end

    it 'deletes existing message' do
      result = adapter.delete_message(message_id)
      expect(result).to be true
      expect(adapter.get_message(message_id)).to be_nil
    end

    it 'returns false for non-existent message' do
      result = adapter.delete_message('non_existent')
      expect(result).to be false
    end
  end
end
