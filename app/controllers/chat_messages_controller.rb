class ChatMessagesController < ApplicationController
  include ChatContexts

  def create
    # Archived or cleared from another screen while this page was open: what
    # was said goes into the conversation that took its place.
    shown = current_household.chat_sessions.app.current.find_by(id: params[:chat_session_id])
    @chat_session = shown || ChatSession.for_context(current_household, context_record)
    content = params.dig(:chat_message, :content).to_s.strip

    if content.blank?
      redirect_to chat_path_for(@chat_session)
      return
    end

    @message = @chat_session.chat_messages.create!(role: "user", content: content)
    CompanionReplyJob.perform_later(@chat_session.id)

    respond_to do |format|
      format.turbo_stream { redirect_to chat_path_for(@chat_session), status: :see_other if shown.nil? }
      format.html { redirect_to chat_path_for(@chat_session) }
    end
  end
end
