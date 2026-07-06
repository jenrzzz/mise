class CreateChatSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :chat_sessions do |t|
      t.references :household, null: false, foreign_key: true
      t.string :context_type, null: false, default: "freeform" # freeform | recipe | meal_plan
      t.bigint :context_id
      t.string :title
      t.timestamps

      t.index %i[household_id context_type context_id]
    end
  end
end
