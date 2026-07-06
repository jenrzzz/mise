class MealPlansController < ApplicationController
  def show
    week = params[:week].present? ? Date.parse(params[:week]) : Date.current
    monday = week.beginning_of_week(:monday)

    @meal_plan = current_household.meal_plans
                                  .includes(planned_meals: { recipe: :recipe_ingredients })
                                  .find_or_create_by!(week_starting: monday)
    @recipes = current_household.recipes.order(:title)
    @shopping_list = @meal_plan.shopping_lists.order(created_at: :desc).first
  rescue Date::Error
    redirect_to plan_path
  end

  # One-click "Add to Meal Plan" from a recipe: drops the recipe on the first
  # dinner-less day of the current week (from today), falling back to today.
  def add_recipe
    recipe = current_household.recipes.find(params[:recipe_id])
    meal_plan = current_household.meal_plans
                                 .find_or_create_by!(week_starting: Date.current.beginning_of_week(:monday))

    date = meal_plan.next_open_date
    meal_plan.planned_meals.create!(recipe: recipe, date: date, meal_type: "dinner")

    redirect_back fallback_location: plan_path,
                  notice: "#{recipe.title} planned for #{date == Date.current ? 'today' : date.strftime('%A')}."
  end
end
