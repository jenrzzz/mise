# The conversations put away, to read, pick up again or delete.
class ChatArchivesController < ApplicationController
  def index
    @chat_sessions = current_household.chat_sessions.app.archived.with_opening
  end

  def show
    @chat_session = current_household.chat_sessions.app.archived.find_by(id: params[:id])
    redirect_to chat_archives_path, alert: "That conversation isn't in the archive any more." if @chat_session.nil?
  end
end
