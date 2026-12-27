# A conversation put away: kept to read or pick up again, while the next
# message in its place starts a new one.
class AddArchivedAtToChatSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :chat_sessions, :archived_at, :datetime
  end
end
