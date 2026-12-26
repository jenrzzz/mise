module Api
  module V1
    #   GET    /api/v1/recipes?q=&tag=<id>&quick=1&page=   → { recipes, total, next_page, tags }
    #   GET    /api/v1/recipes/:id                          → the recipe, ingredients and steps
    #   DELETE /api/v1/recipes/:id
    #   POST   /api/v1/recipes/capture { input }            → 202 a capture (RecipeCapturesController)
    #   POST   /api/v1/recipes/:id/refine { instruction }   → { summary, recipe }; can take a minute
    #   POST   /api/v1/recipes/:id/plan { today }           → { date, day, plan }: this week's next open dinner,
    #                                                         counting from the phone's own today
    class RecipesController < BaseController
      PER_PAGE = 30

      before_action :set_recipe, only: %i[show destroy refine plan]
      before_action :require_ai!, only: %i[capture refine]

      def index
        recipes = current_household.recipes.includes(:tags).search(params[:q]).recent
        recipes = recipes.with_tag(params[:tag]) if params[:tag].present?
        recipes = recipes.quick if params[:quick].present?
        page = recipes.page(params[:page]).per(PER_PAGE)

        render json: {
          recipes: page.map { |recipe| shapes.recipe_summary(recipe) },
          total: page.total_count, next_page: page.next_page,
          # The filters worth offering: the ones some recipe here carries.
          tags: Tag.where(category: %w[dietary effort cuisine]).where(id: RecipeTag.where(recipe: current_household.recipes).select(:tag_id))
                   .order(:category, :name).map { |tag| { id: tag.id, name: tag.name, category: tag.category } }
        }
      end

      def show
        render json: shapes.recipe(@recipe)
      end

      def destroy
        @recipe.destroy
        head :no_content
      end

      def capture
        input = params[:input].to_s.strip
        if input.blank?
          return render_error("Give me something to work with: paste a recipe, a link, or describe the dish.", :unprocessable_entity)
        end

        capture = current_household.recipe_captures.create!(input: input)
        RecipeCaptureJob.perform_later(capture.id)
        render json: RecipeCapturesController.shape(capture), status: :accepted
      end

      def refine
        instruction = params[:instruction].to_s.strip
        return render_error("Say what should be different.", :unprocessable_entity) if instruction.blank?

        summary = RecipeAI::Refiner.new.refine!(@recipe, instruction)
        render json: { summary: summary, recipe: shapes.recipe(@recipe.reload) }
      rescue RecipeAI::Error, RubyLLM::Error, ActiveRecord::RecordInvalid => e
        render_error RecipeCapture.failure_message_for(e), :unprocessable_entity
      end

      def plan
        today = params[:today].present? ? Date.iso8601(params[:today]) : Date.current
        meal_plan = current_household.meal_plans.find_or_create_by!(week_starting: today.beginning_of_week(:monday))
        date = meal_plan.next_open_date(from: today)
        meal_plan.planned_meals.create!(recipe: @recipe, date: date, meal_type: "dinner")
        render json: { date: date.to_s, day: date == today ? "today" : date.strftime("%A"), plan: shapes.plan(meal_plan) },
               status: :created
      rescue Date::Error
        render_error "today is a date like 2026-07-13", :unprocessable_entity
      end

      private

      def set_recipe
        @recipe = current_household.recipes.find(params[:id])
      end
    end
  end
end
