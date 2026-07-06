module Companions
  module Tools
    class AddToMealPlan < Base
      description "Add a recipe from the collection to the meal plan. Without a " \
                  "date, picks the first day this week that doesn't have that meal planned."
      param :recipe_id, type: "integer", desc: "ID of the recipe to plan"
      param :date, desc: "YYYY-MM-DD", required: false
      param :meal_type, desc: "breakfast, lunch, dinner, or snack (default dinner)", required: false
      param :servings, type: "integer", desc: "Override the recipe's servings", required: false

      def name = "add_to_meal_plan"

      def execute(recipe_id:, date: nil, meal_type: nil, servings: nil)
        recipe = @household.recipes.find_by(id: recipe_id)
        return { error: "No recipe with id #{recipe_id} in this household" }.to_json unless recipe

        meal_type = PlannedMeal::MEAL_TYPES.include?(meal_type) ? meal_type : "dinner"
        target = date.present? ? Date.parse(date) : nil
        plan = @household.meal_plans.find_or_create_by!(
          week_starting: (target || Date.current).beginning_of_week(:monday)
        )
        target ||= plan.next_open_date(meal_type: meal_type)

        meal = plan.planned_meals.create!(recipe: recipe, date: target, meal_type: meal_type, servings: servings)
        emit_event("📅 #{recipe.title} planned for #{meal.date.strftime('%A')} #{meal.meal_type}")

        { planned: recipe.title, date: meal.date.to_s, day: meal.date.strftime("%A"),
          meal_type: meal.meal_type }.to_json
      rescue Date::Error
        { error: "Invalid date '#{date}' — use YYYY-MM-DD" }.to_json
      rescue ActiveRecord::RecordInvalid => e
        { error: e.record.errors.full_messages.to_sentence }.to_json
      end
    end
  end
end
