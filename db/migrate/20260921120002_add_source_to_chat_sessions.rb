# Where a chat session came from: "app" for the kitchen chat in mise, or
# "hob:<agent>" for a consultation an agent opened through the sentinel
# (mise.chefs.ask). The app's own sessions are found by context alone, so a
# consultation never becomes the household's freeform chat.
class AddSourceToChatSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :chat_sessions, :source, :string, null: false, default: "app"
    add_index :chat_sessions, [ :household_id, :source ]
  end
end
