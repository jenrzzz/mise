module RecipeAI
  # Serializes a recipe into the RecipeSchema wire shape, used when handing
  # an existing recipe to the AI (refinement, chat context).
  module Serializer
    module_function

    def recipe(recipe)
      {
        "id" => recipe.id,
        "title" => recipe.title,
        "description" => recipe.description,
        "servings" => recipe.servings,
        "prep_time_minutes" => recipe.prep_time_minutes,
        "cook_time_minutes" => recipe.cook_time_minutes,
        "source_url" => recipe.source_url,
        "source_notes" => recipe.source_notes,
        "ingredients" => recipe.ordered_ingredients.map do |ri|
          {
            "name" => ri.ingredient.name,
            "quantity" => ri.quantity&.to_f,
            "unit" => ri.unit,
            "preparation" => ri.preparation,
            "optional" => ri.optional,
            "category" => ri.ingredient.category
          }
        end,
        "steps" => recipe.ordered_steps.map do |step|
          { "instruction" => step.instruction, "duration_minutes" => step.duration_minutes }
        end,
        "tags" => recipe.tags.map { |tag| { "name" => tag.name, "category" => tag.category } }
      }
    end
  end
end
