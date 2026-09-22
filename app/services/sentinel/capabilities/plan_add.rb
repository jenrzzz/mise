module Sentinel
  module Capabilities
    # mise.plan.add: a recipe, or a note, on a day.
    class PlanAdd < Base
      CAPABILITY = {
        "name" => "mise.plan.add",
        "description" => "Put a meal on the household's plan in mise: a recipe from the collection (`recipe_id`), or " \
                         "a `note` when there is no recipe (\"leftovers\", \"eating out\", \"Tessa's parents\"). " \
                         "`meal_type` is dinner unless told otherwise. Without a `date`, the first day of the current " \
                         "week from today that has no such meal. Returns { meal: #{MEAL}, plan: { id, week_starting } }. " \
                         "Look at mise.plan first: adding to a day that already has that meal makes two.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "recipe_id" => { "type" => "integer", "description" => "A recipe id from mise.recipes" },
            "note" => { "type" => "string", "maxLength" => 200, "description" => "Instead of a recipe: what the meal is" },
            "date" => { "type" => "string", "description" => "YYYY-MM-DD; default the first open day this week" },
            "meal_type" => { "type" => "string", "enum" => MEAL_TYPES, "default" => "dinner" },
            "servings" => { "type" => "integer", "minimum" => 1, "description" => "Override the recipe's servings" }
          },
          "additionalProperties" => false
        }
      }.freeze

      def call
        recipe_id = integer_argument("recipe_id")
        note = arguments["note"].presence
        raise Error, "recipe_id or note is required" if recipe_id.nil? && note.nil?

        recipe = recipe_id && recipe!(recipe_id)
        meal_type = enum_argument("meal_type", MEAL_TYPES, default: "dinner")
        date = date_argument("date")
        plan = household.meal_plans.find_or_create_by!(week_starting: (date || Date.current).beginning_of_week(:monday))
        date ||= plan.next_open_date(meal_type: meal_type)

        meal = plan.planned_meals.create!(recipe: recipe, date: date, meal_type: meal_type, notes: note,
                                          servings: integer_argument("servings"))
        noticed("meal" => Serialize.meal(meal), "plan" => { "id" => plan.id, "week_starting" => plan.week_starting.to_s })
      end
    end
  end
end
