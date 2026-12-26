module Api
  module V1
    # Where the chefs got to with what was handed to them: from the app's
    # capture sheet or its share extension (POST /api/v1/recipes/capture).
    #
    #   GET /api/v1/recipe_captures       → { captures }: still going, or failed in the last hour
    #   GET /api/v1/recipe_captures/:id   → { id, status, input, error, recipe }
    class RecipeCapturesController < BaseController
      # A job that hasn't answered in this long isn't going to.
      STALE = 15.minutes

      def self.shape(capture)
        {
          id: capture.id, status: capture.status, input: capture.input.truncate(200), error: capture.error_message,
          recipe: capture.recipe && Sentinel::Serialize.recipe_summary(capture.recipe),
          created_at: capture.created_at.utc.iso8601
        }
      end

      def index
        captures = current_household.recipe_captures
        current = captures.pending.where(created_at: STALE.ago..).or(captures.failed.where(updated_at: 1.hour.ago..))
        render json: { captures: current.order(:created_at).map { |capture| self.class.shape(capture) } }
      end

      def show
        render json: self.class.shape(current_household.recipe_captures.find(params[:id]))
      end
    end
  end
end
