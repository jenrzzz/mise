module Sentinel
  module Capabilities
    # mise.recipe.add: a recipe into the collection, either already
    # structured (the agent is a model too) or as whatever the household
    # has: a URL or pasted text, which mise's extractor turns into a recipe
    # in the background.
    class RecipeAdd < Base
      # RecipeAI's extraction schema, minus what only extraction needs
      # (change_summary) and with the nested requirements loosened: an
      # ingredient needs a name, a step an instruction, and the rest is nil.
      RECIPE_SCHEMA = RecipeAI::RecipeSchema::JSON_SCHEMA.deep_stringify_keys.then do |schema|
        props = schema["properties"].except("change_summary")
        props["ingredients"] = props["ingredients"].merge("items" => props["ingredients"]["items"].merge("required" => %w[name]))
        props["steps"] = props["steps"].merge("items" => props["steps"]["items"].merge("required" => %w[instruction]))
        { "type" => "object", "properties" => props, "required" => %w[title ingredients steps], "additionalProperties" => false }
      end.freeze

      CAPABILITY = {
        "name" => "mise.recipe.add",
        "description" => "Save a recipe to the household's collection in mise. Either give `recipe`, structured " \
                         "(title, servings, times, ingredients with canonical lowercase singular names and a " \
                         "category, steps in imperative voice, 2-5 tags), and it is saved at once: { recipe }. Or give " \
                         "`input`, a URL or the recipe as the household has it (pasted text, rough notes), and mise's " \
                         "extractor structures it in the background: { capture: { id, status: pending } }, which " \
                         "mise.recipe.get { capture } follows up in a minute or two. Search mise.recipes first: the " \
                         "collection may already have it.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "recipe" => RECIPE_SCHEMA.merge("description" => "The recipe, structured; saved as given"),
            "input" => { "type" => "string", "maxLength" => 20_000,
                         "description" => "A URL, or the recipe in whatever form it came: mise extracts it" }
          },
          "additionalProperties" => false
        }
      }.freeze

      def call
        recipe, input = arguments.values_at("recipe", "input")
        raise Error, "recipe or input is required" if recipe.blank? && input.blank?
        raise Error, "give recipe or input, not both" if recipe.present? && input.present?

        recipe.present? ? structured(recipe) : capture(input.to_s.strip)
      end

      private

      def structured(data)
        raise Error, "recipe must be an object" unless data.is_a?(Hash)
        raise Error, "recipe needs a title" if data["title"].blank?

        data = data.merge("source_notes" => [ data["source_notes"].presence, "added by #{agent}" ].compact.join("; "))
        saved = RecipeAI::Builder.new(household).create!(data)
        noticed("recipe" => Serialize.recipe(saved))
      end

      def capture(input)
        raise Unavailable, "mise's recipe extractor is not configured; send the recipe structured instead" unless RecipeAI.configured?

        capture = household.recipe_captures.create!(input: input)
        RecipeCaptureJob.perform_later(capture.id)
        noticed("capture" => { "id" => capture.id, "status" => capture.status, "error" => nil },
                "note" => "mise is extracting the recipe; ask mise.recipe.get { capture: #{capture.id} } in a minute or two")
      end
    end
  end
end
