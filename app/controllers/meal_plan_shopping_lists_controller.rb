class MealPlanShoppingListsController < ApplicationController
  def create
    meal_plan = current_household.meal_plans.find(params[:meal_plan_id])

    if meal_plan.planned_meals.with_recipe.none?
      redirect_to plan_path(week: meal_plan.week_starting),
                  alert: "Plan a few meals first — there's nothing to shop for yet."
      return
    end

    list = ShoppingListGenerator.new(meal_plan).generate!
    redirect_to shopping_list_path(list),
                notice: "Shopping list ready — #{list.shopping_items.count} items across #{list.items_by_section.size} sections."
  end
end
