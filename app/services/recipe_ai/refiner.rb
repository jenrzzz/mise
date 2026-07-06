module RecipeAI
  # Applies a natural-language edit ("make it dairy-free", "double it",
  # "actually it was 2 tbsp of butter") to an existing recipe.
  class Refiner
    def refine!(recipe, instruction)
      raise NotConfiguredError, "No Anthropic API key configured" unless RecipeAI.configured?

      request = instruction.to_s.strip
      raise ExtractionError, "Tell me what to change" if request.blank?

      data = request_revision(recipe, request)
      raise ExtractionError, "The AI returned an empty revision" if data["title"].blank?

      Builder.new(recipe.household).apply!(recipe, data)
      data["change_summary"].presence || "Recipe updated"
    end

    private

    def request_revision(recipe, request)
      chat = RecipeAI.chat
        .with_instructions(instructions)
        .with_schema(RecipeSchema::JSON_SCHEMA)
      response = chat.ask(<<~MSG)
        Current recipe:

        #{JSON.pretty_generate(Serializer.recipe(recipe))}

        Requested change: #{request}
      MSG

      AIGateway.record_usage!(chat: chat, role: :extractor, ref: "recipe/#{recipe.id}", household: recipe.household)
      RecipeAI.parse_content(response.content)
    end

    def instructions
      <<~PROMPT
        You revise recipes for Mise, a home meal-planning app. You receive a recipe as
        JSON and a change request in plain language. Return the COMPLETE revised recipe
        as JSON matching this schema exactly:

        #{RecipeSchema.as_prompt_json}

        Rules:
        - Make the requested change and its necessary consequences (scaling servings
          scales quantities; a substitution updates affected steps), nothing else.
        - Keep everything the user didn't ask to change byte-for-byte identical where
          possible, including source_url and source_notes.
        - Ingredient names stay canonical: lowercase, singular, prep in preparation.
        - Every ingredient needs a quantity or a preparation note.
        - Set change_summary to one plain sentence describing what you changed.
        - If the request isn't something you can express in the recipe structure,
          make no changes and explain why in change_summary.
        - Respond with ONLY the JSON object. No prose, no code fences.
      PROMPT
    end
  end
end
