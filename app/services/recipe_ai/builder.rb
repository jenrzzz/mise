module RecipeAI
  # Persists an extracted recipe hash (see RecipeSchema) as real records,
  # resolving ingredient and tag names to existing rows where possible.
  class Builder
    def initialize(household)
      @household = household
    end

    def create!(data)
      recipe = @household.recipes.build
      apply!(recipe, data)
    end

    def apply!(recipe, data)
      Recipe.transaction do
        recipe.assign_attributes(recipe_attributes(data))
        recipe.recipe_ingredients.destroy_all if recipe.persisted?
        recipe.recipe_steps.destroy_all if recipe.persisted?
        recipe.save!

        build_ingredients(recipe, Array(data["ingredients"]))
        build_steps(recipe, Array(data["steps"]))
        assign_tags(recipe, Array(data["tags"]))
      end
      recipe
    end

    private

    def recipe_attributes(data)
      attrs = {
        title: data["title"],
        description: data["description"].presence,
        servings: data["servings"].presence || 4,
        prep_time_minutes: data["prep_time_minutes"],
        cook_time_minutes: data["cook_time_minutes"],
        source_notes: data["source_notes"].presence
      }
      attrs[:source_url] = data["source_url"].presence if data.key?("source_url")
      attrs
    end

    def build_ingredients(recipe, ingredients)
      ingredients.each_with_index do |attrs, index|
        name = attrs["name"].to_s.strip
        next if name.blank?

        recipe.recipe_ingredients.create!(
          ingredient: find_or_create_ingredient(name, attrs["category"]),
          quantity: attrs["quantity"],
          unit: attrs["unit"].presence,
          preparation: preparation_for(attrs),
          optional: !!attrs["optional"],
          position: index + 1
        )
      end
    end

    def preparation_for(attrs)
      prep = attrs["preparation"].presence
      return prep if prep
      # RecipeIngredient requires a quantity or a preparation note
      attrs["quantity"].blank? ? "as needed" : nil
    end

    def build_steps(recipe, steps)
      steps.each_with_index do |attrs, index|
        instruction = attrs["instruction"].to_s.strip
        next if instruction.blank?

        recipe.recipe_steps.create!(
          instruction: instruction,
          duration_minutes: attrs["duration_minutes"],
          position: index + 1
        )
      end
    end

    def assign_tags(recipe, tags)
      resolved = tags.filter_map do |attrs|
        name = attrs["name"].to_s.strip.downcase
        category = attrs["category"]
        next if name.blank? || Tag::CATEGORIES.exclude?(category)

        Tag.where(category: category).where("LOWER(name) = ?", name).first ||
          Tag.create!(name: name, category: category)
      end
      recipe.tags = resolved.uniq
    end

    def find_or_create_ingredient(name, category)
      Ingredient.where("LOWER(name) = ?", name.downcase).first ||
        Ingredient.create!(
          name: name,
          category: Ingredient::CATEGORIES.include?(category) ? category : "other"
        )
    end
  end
end
