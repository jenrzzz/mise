module Api
  module V1
    # The conversations put away (docs/API.md).
    class ChatArchivesController < BaseController
      include ChatShape

      def index
        render json: {
          archives: archived.with_opening.map do |session|
            { id: session.id, title: session.display_title, opening: session.opening&.truncate(200),
              message_count: session.message_count, archived_at: session.archived_at.utc.iso8601 }
          end
        }
      end

      def show
        render json: shape(archived.find(params[:id]))
      end

      private

      def archived
        current_household.chat_sessions.app.archived
      end
    end
  end
end
