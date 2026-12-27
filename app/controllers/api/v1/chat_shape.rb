module Api
  module V1
    # A conversation as the app gets it, current or archived.
    module ChatShape
      private

      def shape(session)
        replying = session.replying?
        {
          id: session.id, title: session.display_title, context_type: session.context_type, context_id: session.context_id,
          archived: session.archived?, restorable: session.restorable?,
          replying: replying, draft: (Rails.cache.read(Companions::Responder.draft_key(session)) if replying),
          prompts: helpers.quick_prompts_for(session),
          messages: session.ordered_messages.map do |message|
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
