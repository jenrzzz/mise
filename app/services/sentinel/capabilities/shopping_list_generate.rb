module Sentinel
  module Capabilities
    # mise.shopping_list.generate: the week's plan, consolidated into a list.
    class ShoppingListGenerate < Base
      CAPABILITY = {
        "name" => "mise.shopping_list.generate",
        "description" => "Build the shopping list for a week's meal plan in mise: every planned recipe's ingredients, " \
                         "scaled to servings and consolidated (one line for chicken thighs, not three), in store order. " \
                         "The plan's list is rebuilt from scratch, so anything added by hand to that list is dropped; " \
                         "add those again afterwards with mise.shopping_list.add. Returns { list: {...}, notice }. Fails " \
                         "when the week has no recipes planned.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => { "week" => WEEK },
          "additionalProperties" => false
        }
      }.freeze

      def call
        monday = week_start
        plan = household.meal_plans.for_week(monday).first
        raise Error, "nothing is planned for the week of #{monday}" if plan.nil? || plan.planned_meals.with_recipe.none?

        list = ShoppingListGenerator.new(plan).generate!
        noticed("list" => Serialize.shopping_list(list))
      end
    end
  end
end
