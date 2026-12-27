class ChatSessionsController < ApplicationController
  include ChatContexts

  before_action :set_chat_session, only: %i[archive restore destroy]

  def show
    @chat_session = ChatSession.for_context(current_household, context_record)
    @archived_count = current_household.chat_sessions.app.archived.count
  end

  def archive
    @chat_session.archive!
    redirect_to chat_path_for(@chat_session), notice: "Archived. Here's a fresh start.", status: :see_other
  end

  def restore
    return redirect_to(chat_path_for(@chat_session), status: :see_other) unless @chat_session.archived?
    return redirect_to(chat_archive_path(@chat_session), alert: "What that one was about is gone, so it can only be read.", status: :see_other) unless @chat_session.restorable?

    @chat_session.restore!
    redirect_to chat_path_for(@chat_session), notice: "Picked back up where you left off.", status: :see_other
  end

  # For good: a conversation cleared from its page, or deleted from the archive.
  def destroy
    @chat_session.destroy!
    if @chat_session.archived?
      redirect_to chat_archives_path, notice: "Deleted.", status: :see_other
    else
      redirect_to chat_path_for(@chat_session), notice: "Cleared.", status: :see_other
    end
  end

  private

  # Gone already: someone else in the house cleared it first.
  def set_chat_session
    @chat_session = current_household.chat_sessions.app.find_by(id: params[:id])
    redirect_to chat_path, alert: "That conversation is already gone.", status: :see_other if @chat_session.nil?
  end
end
