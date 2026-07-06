class CompanionReplyJob < ApplicationJob
  queue_as :default

  def perform(chat_session_id)
    session = ChatSession.find(chat_session_id)

    begin
      Companions::Responder.new(session).respond!
    rescue RecipeAI::NotConfiguredError
      Companions::Responder.broadcast_error(
        session,
        "The companions need an Anthropic API key before they can talk (set ANTHROPIC_API_KEY)."
      )
    rescue StandardError => e
      Rails.logger.error("CompanionReplyJob failed: #{e.class} #{e.message}")
      Companions::Responder.broadcast_error(
        session,
        "The companions stepped out of the kitchen for a moment (#{e.class.name.demodulize}). Try again."
      )
    end
  end
end
