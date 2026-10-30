module RecipeAI
  # JSON schema shared by extraction and refinement. Passed to ruby_llm's
  # with_schema (enforced natively on providers that support it) and embedded
  # in the prompt for those that don't. Anthropic's native structured outputs
  # reject any object schema that omits `additionalProperties: false` with a
  # 400, so every object level here sets it explicitly.
  module RecipeSchema
    INGREDIENT = {
      type: "object",
      properties: {
        name: { type: "string", description: "Canonical grocery name, lowercase, singular (e.g. 'yellow onion', 'ground beef')" },
        quantity: { type: [ "number", "null" ], description: "Numeric amount, null if unstated (convert fractions: 1/2 -> 0.5)" },
        unit: { type: [ "string", "null" ], description: "Unit as written (cup, tbsp, lb, g); null for countable items" },
        preparation: { type: [ "string", "null" ], description: "Prep note like 'diced', 'melted', 'to taste'" },
        optional: { type: "boolean" },
        category: { type: "string", enum: Ingredient::CATEGORIES }
      },
      required: %w[name quantity unit preparation optional category],
      additionalProperties: false
    }.freeze

    STEP = {
      type: "object",
      properties: {
        instruction: { type: "string", description: "One discrete action, imperative voice" },
        duration_minutes: { type: [ "integer", "null" ], description: "Only when stated or strongly implied" }
      },
      required: %w[instruction duration_minutes],
      additionalProperties: false
    }.freeze

    TAG = {
      type: "object",
      properties: {
        name: { type: "string", description: "Short lowercase tag (e.g. 'italian', 'vegetarian', 'weeknight')" },
        category: { type: "string", enum: Tag::CATEGORIES }
      },
      required: %w[name category],
      additionalProperties: false
    }.freeze

    JSON_SCHEMA = {
      type: "object",
      properties: {
        title: { type: [ "string", "null" ], description: "Recipe title; null ONLY if the input contains nothing food-related" },
        description: { type: [ "string", "null" ], description: "One or two appetizing sentences about the dish" },
        servings: { type: [ "integer", "null" ] },
        prep_time_minutes: { type: [ "integer", "null" ] },
        cook_time_minutes: { type: [ "integer", "null" ] },
        source_notes: { type: [ "string", "null" ], description: "Attribution or provenance mentioned in the input (e.g. 'Grandma's recipe', 'adapted from NYT')" },
        ingredients: { type: "array", items: INGREDIENT },
        steps: { type: "array", items: STEP },
        tags: { type: "array", items: TAG },
        change_summary: { type: [ "string", "null" ], description: "Only when revising an existing recipe: one sentence describing what changed" }
      },
      required: %w[title description servings prep_time_minutes cook_time_minutes source_notes ingredients steps tags change_summary],
      additionalProperties: false
    }.freeze

    def self.as_prompt_json
      JSON.pretty_generate(JSON_SCHEMA)
    end
  end
end
