class PlannedMealsController < ApplicationController
  before_action :set_meal_plan

  def create
    # Someone else's recipe is not there.
    current_household.recipes.find(planned_meal_params[:recipe_id]) if planned_meal_params[:recipe_id].present?
    meal = @meal_plan.planned_meals.build(planned_meal_params)

    if meal.recipe.nil? && meal.notes.blank?
      return redirect_to plan_path(week: @meal_plan.week_starting), alert: "Pick a recipe to put on #{meal.date&.strftime('%A') || 'that day'}."
    end

    if meal.save
      redirect_to plan_path(week: @meal_plan.week_starting),
                  notice: "#{meal.display_name} planned for #{meal.date.strftime('%A')}."
    else
      redirect_to plan_path(week: @meal_plan.week_starting),
                  alert: meal.errors.full_messages.to_sentence
    end
  end

  def destroy
    meal = @meal_plan.planned_meals.find(params[:id])
    meal.destroy
    redirect_to plan_path(week: @meal_plan.week_starting), notice: "Removed #{meal.display_name}."
  end

  private

  def set_meal_plan
    @meal_plan = current_household.meal_plans.find(params[:meal_plan_id])
  end

  def planned_meal_params
    params.require(:planned_meal).permit(:recipe_id, :date, :meal_type, :servings, :notes)
  end
end
