module Companions
  module Tools
    # Household tools the companions can call. Each declares its effects in
    # hob terms: these all sink to the `household` realm (visible to everyone
    # in the house), which is also mise's only realm. When mise moves onto
    # hob these become app-hosted webhook tools.
    class Base < RubyLLM::Tool
      def initialize(chat_session)
        super()
        @session = chat_session
        @household = chat_session.household
      end

      private

      # Drops a visible event line into the chat ("Added 3 items to the list")
      # so actions are auditable in the conversation log itself.
      def emit_event(text)
        message = @session.chat_messages.create!(role: "event", content: text)
        Turbo::StreamsChannel.broadcast_append_to(
          @session,
          target: "chat-messages",
          partial: "chat_messages/chat_message",
          locals: { message: message }
        )
        message
      end
    end
  end
end
