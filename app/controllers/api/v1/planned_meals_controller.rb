module Api
  module V1
    # Both answer with the plan as it now stands.
    #
    #   POST   /api/v1/meal_plans/:meal_plan_id/planned_meals { recipe_id, date, meal_type, servings, notes }
    #   DELETE /api/v1/meal_plans/:meal_plan_id/planned_meals/:id
    class PlannedMealsController < BaseController
      before_action { @meal_plan = current_household.meal_plans.find(params[:meal_plan_id]) }

      def create
        attributes = params.permit(:recipe_id, :date, :meal_type, :servings, :notes)
        # Someone else's recipe is not there.
        current_household.recipes.find(attributes[:recipe_id]) if attributes[:recipe_id].present?
        @meal_plan.planned_meals.create!(attributes)
        render json: shapes.plan(@meal_plan), status: :created
      end

      def destroy
        @meal_plan.planned_meals.find(params[:id]).destroy
        render json: shapes.plan(@meal_plan)
      end
    end
  end
end
