module Sentinel
  module Capabilities
    # mise.plan: a week's meal plan, every day of it.
    class Plan < Base
      CAPABILITY = {
        "name" => "mise.plan",
        "description" => "The household's meal plan for a week in mise: { id, week_starting, week_ending, notes, days: " \
                         "[{ date, day, meals: [#{MEAL}] }], shopping_list: { id, status, items, unchecked } or null, " \
                         "notice }. Every day of the week is listed, so a day with no meals is one with an empty " \
                         "`meals`. A meal with no recipe is a note (\"leftovers\", \"eating out\"). `id` is null when " \
                         "nothing has been planned for that week yet.",
        "kind" => "read",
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
        noticed("plan" => Serialize.plan(plan, week_starting: monday))
      end
    end
  end
end
