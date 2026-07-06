class CreateAIUsageEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_usage_events do |t|
      t.references :household, null: true, foreign_key: true
      t.string :surface, null: false, default: "mise"
      t.string :role, null: false # model role: extractor, companion, ...
      t.string :model, null: false
      t.integer :input_tokens
      t.integer :output_tokens
      t.string :ref # what this call was for, e.g. "recipe/42", "chat_session/7"
      t.datetime :created_at, null: false

      t.index :role
      t.index :created_at
    end
  end
end
