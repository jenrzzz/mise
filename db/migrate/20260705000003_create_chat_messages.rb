class CreateChatMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :chat_messages do |t|
      t.references :chat_session, null: false, foreign_key: true
      t.string :role, null: false # user | assistant | event
      t.string :speaker # saffron | maggie (assistant messages only)
      t.text :content, null: false
      t.jsonb :metadata, null: false, default: {}
      t.datetime :created_at, null: false

      t.index %i[chat_session_id created_at]
    end
  end
end
