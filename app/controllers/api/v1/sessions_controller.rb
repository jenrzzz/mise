module Api
  module V1
    # Whose key this is, and what this kitchen can do.
    #
    #   GET    /api/v1/session   → { user, household, surface, ai, companions }
    #   DELETE /api/v1/session   signing out: the key stops working
    class SessionsController < BaseController
      def show
        render json: {
          user: { name: current_user.name, email: current_user.email },
          household: current_household.name,
          surface: @current_key.surface,
          ai: AIGateway.configured?,
          companions: Companions::PERSONAS.values.map { |p| { key: p.key, name: p.name, emoji: p.emoji, tagline: p.tagline } }
        }
      end

      def destroy
        @current_key.destroy
        head :no_content
      end
    end
  end
end
