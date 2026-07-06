class ChatMessagesController < ApplicationController
  def create
    @chat_session = current_household.chat_sessions.find(params[:chat_session_id])
    content = params.dig(:chat_message, :content).to_s.strip

    if content.blank?
      redirect_to chat_path_for(@chat_session)
      return
    end

    @message = @chat_session.chat_messages.create!(role: "user", content: content)
    CompanionReplyJob.perform_later(@chat_session.id)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to chat_path_for(@chat_session) }
    end
  end

  private

  def chat_path_for(session)
    if session.context_type == "freeform"
      chat_path
    else
      chat_path(context_type: session.context_type, context_id: session.context_id)
    end
  end
end
