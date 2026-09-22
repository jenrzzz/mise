module Sentinel
  # The shapes mise's capabilities answer with, string-keyed, dates as
  # YYYY-MM-DD, quantities as numbers. One place, so a recipe looks the
  # same from mise.recipes, mise.recipe.get, and the chefs' context.
  module Serialize
    module_function

    def recipe_summary(recipe)
      {
        "id" => recipe.id, "title" => recipe.title, "description" => recipe.description,
        "servings" => recipe.servings, "total_minutes" => recipe.total_time,
        "prep_minutes" => recipe.prep_time_minutes, "cook_minutes" => recipe.cook_time_minutes,
        "tags" => recipe.tags.map(&:name).sort, "path" => "/recipes/#{recipe.id}"
      }
    end

    def recipe(recipe)
      recipe_summary(recipe).merge(
        "source_url" => recipe.source_url, "source_notes" => recipe.source_notes,
        "ingredients" => recipe.ordered_ingredients.map do |ri|
          { "name" => ri.ingredient.name, "quantity" => number(ri.quantity), "unit" => ri.unit,
            "preparation" => ri.preparation, "optional" => ri.optional, "category" => ri.ingredient.category }
        end,
        "steps" => recipe.ordered_steps.map do |step|
          { "position" => step.position, "instruction" => step.instruction, "duration_minutes" => step.duration_minutes }
        end,
        "created_at" => recipe.created_at.utc.iso8601, "updated_at" => recipe.updated_at.utc.iso8601
      )
    end

    def meal(meal)
      {
        "id" => meal.id, "date" => meal.date.to_s, "day" => meal.date.strftime("%A"), "meal_type" => meal.meal_type,
        "recipe" => meal.recipe && { "id" => meal.recipe.id, "title" => meal.recipe.title },
        "note" => meal.notes, "servings" => meal.effective_servings
      }
    end

    # Every day of the week, planned or not, so an empty day is visible.
    def plan(plan, week_starting: plan&.week_starting)
      meals = plan ? plan.planned_meals.includes(:recipe).ordered.group_by(&:date) : {}
      list = plan&.shopping_lists&.order(created_at: :desc)&.first
      {
        "id" => plan&.id, "week_starting" => week_starting.to_s, "week_ending" => (week_starting + 6).to_s,
        "notes" => plan&.notes,
        "days" => (week_starting..week_starting + 6).map do |date|
          { "date" => date.to_s, "day" => date.strftime("%A"), "meals" => (meals[date] || []).map { |m| meal(m) } }
        end,
        "shopping_list" => list && { "id" => list.id, "status" => list.status, "items" => list.shopping_items.count,
                                     "unchecked" => list.unchecked_items.count }
      }
    end

    def item(item)
      {
        "id" => item.id, "name" => item.display_name, "quantity" => number(item.quantity), "unit" => item.unit,
        "section" => item.effective_section, "checked" => item.checked, "notes" => item.notes
      }
    end

    def shopping_list(list)
      items = list.shopping_items.includes(:ingredient).positioned.to_a
      {
        "id" => list.id, "name" => list.display_name, "status" => list.status,
        "meal_plan" => list.meal_plan && { "id" => list.meal_plan.id, "week_starting" => list.meal_plan.week_starting.to_s },
        "items" => items.map { |i| item(i) }, "count" => items.size, "unchecked" => items.count { |i| !i.checked },
        "updated_at" => list.updated_at.utc.iso8601
      }
    end

    def preference(preference)
      {
        "id" => preference.id, "member" => preference.member, "kind" => preference.kind, "subject" => preference.subject,
        "note" => preference.note, "until" => preference.until_on&.to_s, "source" => preference.source,
        "recorded_at" => preference.created_at.utc.iso8601, "ended_at" => preference.ended_at&.utc&.iso8601
      }
    end

    def number(decimal)
      return nil if decimal.nil?

      decimal == decimal.to_i ? decimal.to_i : decimal.to_f
    end
  end
end
