module Sentinel
  module Capabilities
    # mise.recipes: search the household's collection.
    class Recipes < Base
      DEFAULT_LIMIT = 20
      MAX_LIMIT = 100

      CAPABILITY = {
        "name" => "mise.recipes",
        "description" => "Search the household's recipe collection in mise, most recently changed first. Filter by words " \
                         "in the title or description (`q`), a tag (`tag`: vegetarian, weeknight, italian...), an " \
                         "ingredient it uses (`ingredient`), or a ceiling on total time (`max_minutes`). Returns " \
                         "{ recipes: [#{RECIPE_SUMMARY}], count, total, notice }; `total` is how many matched before " \
                         "`limit`. Use mise.recipe.get for a recipe's ingredients and steps.",
        "kind" => "read",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "q" => { "type" => "string", "description" => "Words to look for in the title or description" },
            "tag" => { "type" => "string", "description" => "A tag name, exactly (case does not matter)" },
            "ingredient" => { "type" => "string", "description" => "An ingredient name the recipe uses (case does not matter)" },
            "max_minutes" => { "type" => "integer", "minimum" => 1, "description" => "Only recipes at or under this total time" },
            "limit" => { "type" => "integer", "minimum" => 1, "maximum" => MAX_LIMIT, "default" => DEFAULT_LIMIT }
          },
          "additionalProperties" => false
        }
      }.freeze

      def call
        recipes = household.recipes.includes(:tags).search(arguments["q"]).recent
        if (tag = arguments["tag"].presence)
          recipes = recipes.joins(:tags).where("LOWER(tags.name) = ?", tag.downcase)
        end
        if (ingredient = arguments["ingredient"].presence)
          recipes = recipes.joins(:ingredients).where("LOWER(ingredients.name) = ?", ingredient.downcase)
        end
        if (max = integer_argument("max_minutes"))
          recipes = recipes.where(
            "COALESCE(total_time_minutes, COALESCE(prep_time_minutes, 0) + COALESCE(cook_time_minutes, 0)) <= ?", max
          )
        end
        recipes = recipes.distinct
        total = recipes.count(:all)
        page = recipes.limit(limit_argument(default: DEFAULT_LIMIT, max: MAX_LIMIT)).map { |r| Serialize.recipe_summary(r) }
        noticed("recipes" => page, "count" => page.size, "total" => total)
      end
    end
  end
end
