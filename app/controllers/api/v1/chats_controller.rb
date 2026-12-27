module Api
  module V1
    # The kitchen chat with Saffron and Maggie: one conversation per context,
    # the same ones the site has. A reply is written in the background
    # (CompanionReplyJob); while `replying`, ask again every second or so,
    # and `draft` is what they have said so far.
    #
    #   GET  /api/v1/chat?context_type=recipe&context_id=42   → the conversation (freeform without a context)
    #   POST /api/v1/chat/messages { content, context_type, context_id }
    #   POST   /api/v1/chats/:id/archive   → put away; the next GET /chat starts a new one
    #   POST   /api/v1/chats/:id/restore   → an archived one, current again
    #   DELETE /api/v1/chats/:id           → gone for good, archived or not
    #
    # Those three name the conversation, so a phone showing an old one can't
    # clear what someone else has started since.
    class ChatsController < BaseController
      include ChatShape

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

      def archive
        named_session.archive!
        head :no_content
      end

      def restore
        return render_error("What that one was about is gone, so it can only be read.", :unprocessable_entity) if named_session.archived? && !named_session.restorable?

        named_session.restore!
        render json: shape(named_session)
      end

      def destroy
        named_session.destroy!
        head :no_content
      end

      private

      def named_session
        @named_session ||= current_household.chat_sessions.app.find(params[:id])
      end

      def chat_session
        @chat_session ||= ChatSession.for_context(current_household, context)
      end

      def context
        case params[:context_type]
        when "recipe" then current_household.recipes.find(params[:context_id])
        when "meal_plan" then current_household.meal_plans.find(params[:context_id])
        end
      end
    end
  end
end
