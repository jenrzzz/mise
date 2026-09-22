module Sentinel
  module Capabilities
    # mise.recipe.get: one recipe in full, or how a capture (mise.recipe.add
    # with `input`) is getting on.
    class RecipeGet < Base
      CAPABILITY = {
        "name" => "mise.recipe.get",
        "description" => "One recipe from mise in full: #{RECIPE_SUMMARY} plus source_url, source_notes, ingredients " \
                         "[{ name, quantity, unit, preparation, optional, category }], and steps [{ position, " \
                         "instruction, duration_minutes }]. Give `id` (from mise.recipes), or `capture` (from " \
                         "mise.recipe.add) to check on a recipe still being extracted: the answer is then { capture: " \
                         "{ id, status: pending | completed | failed, error }, recipe or null }.",
        "kind" => "read",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "id" => { "type" => "integer", "description" => "A recipe id" },
            "capture" => { "type" => "integer", "description" => "A capture id, to see whether its recipe has arrived" }
          },
          "additionalProperties" => false
        }
      }.freeze

      def call
        if (capture_id = integer_argument("capture"))
          capture = household.recipe_captures.find_by(id: capture_id) or raise NotFound, "no capture with id #{capture_id}"
          return noticed("capture" => { "id" => capture.id, "status" => capture.status, "error" => capture.error_message },
                         "recipe" => capture.recipe && Serialize.recipe(capture.recipe))
        end

        id = integer_argument("id") or raise Error, "id or capture is required"
        noticed("recipe" => Serialize.recipe(recipe!(id)))
      end
    end
  end
end
