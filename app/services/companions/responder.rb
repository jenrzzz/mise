module Companions
  # Runs one companion turn: assembles instructions + history + tools, streams
  # the reply into the chat UI, then persists the final segments as messages
  # attributed to Saffron or Maggie.
  #
  # A consultation through hob (Sentinel::Capabilities::ChefsAsk) has no UI
  # to stream into and may not be allowed to act: `broadcast: false` answers
  # in one piece, and `tools: false` gives the companions advice to give and
  # nothing to do.
  class Responder
    SEGMENT_RE = /\[(saffron|maggie)\]/i
    BROADCAST_INTERVAL = 0.25 # seconds between streaming re-renders
    HISTORY_LIMIT = 40 # newest messages replayed; hob will do this properly

    def initialize(chat_session, tools: true, broadcast: true)
      @session = chat_session
      @tools = tools
      @broadcast = broadcast
    end

    def respond!
      raise RecipeAI::NotConfiguredError, "No Anthropic API key configured" unless AIGateway.configured?

      user_message = @session.ordered_messages.where(role: "user").last
      raise RecipeAI::Error, "Nothing to respond to" if user_message.nil?

      chat = build_chat(except: user_message)
      response = stream(chat, user_message.content)

      messages = persist_segments(response.content.to_s)
      AIGateway.record_usage!(chat: chat, role: :companion,
                              ref: "chat_session/#{@session.id}", household: @session.household)
      broadcast_final(messages) if @broadcast
      messages
    end

    # What they have said so far in the reply being written, for a client
    # with no Turbo stream to watch (Api::V1::ChatsController).
    def self.draft_key(session)
      "chat_sessions/#{session.id}/draft"
    end

    def self.broadcast_error(session, text)
      message = session.chat_messages.create!(role: "event", content: text)
      Turbo::StreamsChannel.broadcast_replace_to(
        session,
        target: "chat-streaming",
        partial: "chat_messages/chat_message",
        locals: { message: message }
      )
    end

    private

    def build_chat(except:)
      chat = AIGateway.chat(role: :companion).with_instructions(SystemPrompt.build(@session, tools: @tools))

      @session.ordered_messages.conversational.where.not(id: except.id)
              .last(HISTORY_LIMIT).each do |message|
        content = message.content
        content = "[#{message.speaker}]\n#{content}" if message.speaker.present?
        chat.add_message(role: message.role.to_sym, content: content)
      end

      return chat unless @tools

      chat.with_tools(
        Tools::SearchRecipes.new(@session),
        Tools::AddToMealPlan.new(@session),
        Tools::AddToShoppingList.new(@session),
        Tools::SaveRecipe.new(@session)
      )
    end

    def stream(chat, user_content)
      return chat.ask(user_content) unless @broadcast

      buffer = +""
      last_broadcast_at = 0.0

      chat.ask(user_content) do |chunk|
        next if chunk.content.blank?

        buffer << chunk.content
        now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        if now - last_broadcast_at >= BROADCAST_INTERVAL
          last_broadcast_at = now
          broadcast_streaming(buffer)
        end
      end
    end

    # "[saffron]\ntext[maggie]\ntext" -> messages attributed per speaker
    def persist_segments(content)
      split_segments(content).map do |speaker, text|
        @session.chat_messages.create!(role: "assistant", speaker: speaker, content: text)
      end
    end

    def split_segments(content)
      parts = content.split(SEGMENT_RE)
      lead = parts.shift.to_s.strip

      segments = []
      segments << [ nil, lead ] if lead.present?
      parts.each_slice(2) do |speaker, text|
        text = text.to_s.strip
        segments << [ speaker.downcase, text ] if text.present?
      end
      segments
    end

    def broadcast_streaming(buffer)
      content = buffer.gsub(SEGMENT_RE, "").strip
      Rails.cache.write(self.class.draft_key(@session), content, expires_in: 5.minutes)
      Turbo::StreamsChannel.broadcast_replace_to(
        @session,
        target: "chat-streaming",
        partial: "chat_messages/streaming",
        locals: { content: content }
      )
    end

    def broadcast_final(messages)
      Turbo::StreamsChannel.broadcast_remove_to(@session, target: "chat-streaming")
      messages.each do |message|
        Turbo::StreamsChannel.broadcast_append_to(
          @session,
          target: "chat-messages",
          partial: "chat_messages/chat_message",
          locals: { message: message }
        )
      end
    end
  end
end
