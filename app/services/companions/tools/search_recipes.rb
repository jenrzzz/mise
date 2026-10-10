module Companions
  module Tools
    class SearchRecipes < Base
      description "Search the household's recipe collection. All arguments are " \
                  "optional; no arguments returns the most recent recipes."
      parameter :query, description: "Match against title and description", required: false
      parameter :max_total_minutes, type: "integer", description: "Only recipes at or under this total time", required: false
      parameter :tag, description: "Only recipes with this tag name (e.g. 'weeknight', 'vegetarian')", required: false

      def name = "search_recipes"

      def execute(query: nil, max_total_minutes: nil, tag: nil)
        recipes = @household.recipes.includes(:tags).search(query).recent
        recipes = recipes.joins(:tags).where("LOWER(tags.name) = ?", tag.downcase) if tag.present?
        if max_total_minutes.present?
          recipes = recipes.where(
            "COALESCE(total_time_minutes, COALESCE(prep_time_minutes, 0) + COALESCE(cook_time_minutes, 0)) <= ?",
            max_total_minutes
          )
        end

        results = recipes.limit(10).map do |recipe|
          {
            id: recipe.id,
            title: recipe.title,
            description: recipe.description,
            total_minutes: recipe.total_time,
            servings: recipe.servings,
            tags: recipe.tags.map(&:name)
          }
        end

        { count: results.size, recipes: results }.to_json
      end
    end
  end
end
