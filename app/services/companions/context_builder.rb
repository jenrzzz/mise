module Companions
  # Serializes what's "on screen" for the companions — hob calls this the
  # surface-context stage of the assembly pipeline. Compact JSON, ids included
  # so tool calls can reference things directly.
  class ContextBuilder
    def initialize(chat_session)
      @session = chat_session
      @household = chat_session.household
    end

    def build
      case @session.context_type
      when "recipe" then recipe_context
      when "meal_plan" then meal_plan_context
      else freeform_context
      end
    end

    private

    def recipe_context
      recipe = @session.context
      return freeform_context if recipe.nil?

      <<~CTX
        The user is looking at this recipe right now:

        #{JSON.pretty_generate(RecipeAI::Serializer.recipe(recipe))}
      CTX
    end

    def meal_plan_context
      plan = @session.context
      return freeform_context if plan.nil?

      <<~CTX
        The user is looking at their meal plan for the week of #{plan.week_starting.strftime('%B %-d, %Y')}:

        #{JSON.pretty_generate(serialize_plan(plan))}
      CTX
    end

    def freeform_context
      recent = @household.recipes.recent.limit(12)
      plan = @household.meal_plans.for_week(Date.current).first

      <<~CTX
        Snapshot of the household's kitchen:

        Recipe collection (#{@household.recipes.count} total, most recent first):
        #{JSON.pretty_generate(recent.map { |r| { "id" => r.id, "title" => r.title, "total_minutes" => r.total_time, "servings" => r.servings } })}

        This week's meal plan:
        #{plan ? JSON.pretty_generate(serialize_plan(plan)) : 'Nothing planned yet.'}
      CTX
    end

    def serialize_plan(plan)
      {
        "meal_plan_id" => plan.id,
        "week_starting" => plan.week_starting.to_s,
        "meals" => plan.planned_meals.ordered.map do |meal|
          {
            "date" => meal.date.to_s,
            "day" => meal.date.strftime("%A"),
            "meal_type" => meal.meal_type,
            "recipe_id" => meal.recipe_id,
            "title" => meal.display_name,
            "servings" => meal.effective_servings
          }
        end
      }
    end
  end
end
