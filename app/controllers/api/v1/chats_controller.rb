module Api
  module V1
    # The kitchen chat with Saffron and Maggie: one conversation per context,
    # the same ones the site has. A reply is written in the background
    # (CompanionReplyJob); while `replying`, ask again every second or so,
    # and `draft` is what they have said so far.
    #
    #   GET  /api/v1/chat?context_type=recipe&context_id=42   → the conversation (freeform without a context)
    #   POST /api/v1/chat/messages { content, context_type, context_id }
    class ChatsController < BaseController
      # A reply that hasn't come in this long isn't coming.
      PATIENCE = 5.minutes

      before_action :require_ai!, only: :create

      def show
        render json: shape(chat_session)
      end

      def create
        content = params[:content].to_s.strip
        return render_error("Say something first.", :unprocessable_entity) if content.blank?

        chat_session.chat_messages.create!(role: "user", content: content)
        Rails.cache.delete(Companions::Responder.draft_key(chat_session))
        CompanionReplyJob.perform_later(chat_session.id)
        render json: shape(chat_session), status: :created
      end

      private

      def chat_session
        @chat_session ||= ChatSession.for_context(current_household, context)
      end

      def context
        case params[:context_type]
        when "recipe" then current_household.recipes.find(params[:context_id])
        when "meal_plan" then current_household.meal_plans.find(params[:context_id])
        end
      end

      def shape(session)
        messages = session.ordered_messages.to_a
        last = messages.last
        replying = last&.role == "user" && last.created_at > PATIENCE.ago
        {
          id: session.id, title: session.display_title, context_type: session.context_type, context_id: session.context_id,
          replying: replying, draft: (Rails.cache.read(Companions::Responder.draft_key(session)) if replying),
          prompts: helpers.quick_prompts_for(session),
          messages: messages.map do |message|
            { id: message.id, role: message.role, speaker: message.persona&.short_name, emoji: message.persona&.emoji,
              content: message.content, created_at: message.created_at.utc.iso8601 }
          end
        }
      end

      def helpers
        ApplicationController.helpers
      end
    end
  end
end
