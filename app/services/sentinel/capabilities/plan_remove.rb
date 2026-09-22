module Sentinel
  module Capabilities
    # mise.plan.remove: a meal off the plan. The recipe stays.
    class PlanRemove < Base
      CAPABILITY = {
        "name" => "mise.plan.remove",
        "description" => "Take a meal off the household's plan in mise (`meal_id` from mise.plan): the day is open " \
                         "again, and the recipe stays in the collection. Returns { removed: #{MEAL} }.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => { "meal_id" => { "type" => "integer", "description" => "A meal id from mise.plan" } },
          "required" => %w[meal_id],
          "additionalProperties" => false
        }
      }.freeze

      def call
        id = integer_argument("meal_id", required: true)
        meal = PlannedMeal.joins(:meal_plan).where(meal_plans: { household_id: household.id }).find_by(id: id)
        raise NotFound, "no planned meal with id #{id}" if meal.nil?

        removed = Serialize.meal(meal)
        meal.destroy!
        noticed("removed" => removed)
      end
    end
  end
end
