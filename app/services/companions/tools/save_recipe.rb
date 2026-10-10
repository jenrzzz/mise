module Companions
  module Tools
    class SaveRecipe < Base
      description "Save a recipe composed in this conversation to the household's " \
                  "collection. Provide the complete recipe."
      parameters(
        {
          type: "object",
          properties: { recipe: RecipeAI::RecipeSchema::JSON_SCHEMA.except(:required) },
          required: [ "recipe" ]
        }
      )

      def name = "save_recipe"

      def execute(recipe:)
        data = recipe.deep_stringify_keys
        return { error: "Recipe needs a title" }.to_json if data["title"].blank?

        saved = RecipeAI::Builder.new(@household).create!(data)
        emit_event("📖 Saved #{saved.title} to the collection")

        { saved: saved.title, id: saved.id }.to_json
      rescue ActiveRecord::RecordInvalid => e
        { error: e.record.errors.full_messages.to_sentence }.to_json
      end
    end
  end
end
