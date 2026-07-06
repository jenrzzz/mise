module RecipeAI
  # Turns whatever the user throws at us — a pasted blog post, a URL, rough
  # notes from memory — into a structured recipe hash matching RecipeSchema.
  class Extractor
    URL_ONLY = %r{\Ahttps?://\S+\z}

    def extract(input)
      raise NotConfiguredError, "No Anthropic API key configured" unless RecipeAI.configured?

      text = input.to_s.strip
      raise ExtractionError, "Give me something to work with — paste a recipe, a link, or describe the dish" if text.blank?

      source_url = nil
      if text.match?(URL_ONLY)
        source_url = text
        text = UrlFetcher.fetch(text)
      end

      data = request_extraction(text)

      if data["title"].blank?
        raise ExtractionError, "That didn't look like a recipe — try pasting the ingredients and steps, or describing the dish"
      end

      data["source_url"] = source_url
      data
    end

    private

    def request_extraction(text)
      chat = RecipeAI.chat
        .with_instructions(instructions)
        .with_schema(RecipeSchema::JSON_SCHEMA)
      response = chat.ask("Extract the recipe from this:\n\n#{text}")

      AIGateway.record_usage!(chat: chat, role: :extractor, ref: "recipe_capture")
      RecipeAI.parse_content(response.content)
    end

    def instructions
      <<~PROMPT
        You are the recipe intake for Mise, a home meal-planning app. The user gives you
        a recipe in whatever form they have it: a full pasted-in blog post, the text of a
        recipe website, scanned cookbook text, or a rough from-memory description like
        "mom's chili: brown a pound of beef with an onion, dump in two cans of tomatoes...".

        Turn it into structured JSON matching this schema exactly:

        #{RecipeSchema.as_prompt_json}

        Rules:
        - Be faithful. Never invent quantities, times, or ingredients that aren't stated
          or clearly implied. Unstated numbers are null.
        - Rough descriptions are welcome: structure what's there, split run-on
          instructions into discrete steps, and keep the cook's voice where you can.
        - Ingredient names are canonical grocery items: lowercase, singular, no
          quantities or prep baked in ("yellow onion", not "2 onions, diced" — the
          dicing goes in preparation).
        - Every ingredient needs either a quantity or a preparation note (use
          "to taste" or "as needed" when that's the honest answer).
        - Steps are imperative, one action each. Attach duration_minutes only when the
          text states or strongly implies it.
        - Add 2-5 sensible tags (cuisine, dietary, effort, meal_type, method, season,
          occasion). "weeknight" effort means 30 minutes or less.
        - If servings are unstated, estimate from quantities; if you truly can't, use 4.
        - If the input contains nothing food-related at all, set title to null.
        - change_summary is always null during extraction.
        - Respond with ONLY the JSON object. No prose, no code fences.
      PROMPT
    end
  end
end
