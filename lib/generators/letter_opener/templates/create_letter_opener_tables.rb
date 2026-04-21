class CreateLetterOpenerTables < ActiveRecord::Migration[6.0]
  def change
    create_table :letter_opener_messages do |t|
      t.string :message_id, null: false, index: { unique: true }
      t.text :rich_html
      t.text :plain_html
      t.text :metadata
      t.timestamps
    end

    create_table :letter_opener_attachments do |t|
      t.references :letter_opener_message, null: false, foreign_key: { to_table: :letter_opener_messages }
      t.string :filename, null: false
      t.binary :content, limit: 10.megabytes
      t.timestamps
    end

    add_index :letter_opener_attachments, [:letter_opener_message_id, :filename],
              unique: true, name: 'index_letter_opener_attachments_on_message_and_filename'
  end
end
