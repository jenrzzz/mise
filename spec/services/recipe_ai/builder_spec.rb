require 'rails_helper'

RSpec.describe RecipeAI::Builder do
  let(:household) { create(:household) }
  let(:builder) { described_class.new(household) }

  describe "#create!" do
    it "persists a full recipe from extracted data" do
      recipe = builder.create!(extracted_recipe_data)

      expect(recipe).to be_persisted
      expect(recipe.title).to eq("Weeknight Chili")
      expect(recipe.household).to eq(household)
      expect(recipe.recipe_ingredients.count).to eq(3)
      expect(recipe.recipe_steps.count).to eq(2)
      expect(recipe.tags.map(&:name)).to contain_exactly("weeknight", "american")
    end

    it "positions ingredients and steps in order" do
      recipe = builder.create!(extracted_recipe_data)

      expect(recipe.ordered_ingredients.map { |ri| ri.ingredient.name })
        .to eq([ "ground beef", "yellow onion", "salt" ])
      expect(recipe.ordered_steps.map(&:position)).to eq([ 1, 2 ])
    end

    it "reuses existing ingredients case-insensitively" do
      existing = create(:ingredient, name: "Ground Beef", category: "protein")

      recipe = builder.create!(extracted_recipe_data)

      expect(recipe.ingredients).to include(existing)
      expect(Ingredient.where("LOWER(name) = ?", "ground beef").count).to eq(1)
    end

    it "reuses existing tags case-insensitively" do
      existing = Tag.create!(name: "Weeknight", category: "effort")

      recipe = builder.create!(extracted_recipe_data)

      expect(recipe.tags).to include(existing)
    end

    it "falls back to 'other' for unknown ingredient categories" do
      data = extracted_recipe_data("ingredients" => [
        { "name" => "mystery paste", "quantity" => 1, "unit" => "tbsp", "preparation" => nil, "optional" => false, "category" => "alien" }
      ])

      builder.create!(data)

      expect(Ingredient.find_by(name: "mystery paste").category).to eq("other")
    end

    it "skips tags with invalid categories" do
      data = extracted_recipe_data("tags" => [ { "name" => "bogus", "category" => "vibe" } ])

      recipe = builder.create!(data)

      expect(recipe.tags).to be_empty
    end

    it "gives quantity-less, prep-less ingredients an 'as needed' note" do
      data = extracted_recipe_data("ingredients" => [
        { "name" => "olive oil", "quantity" => nil, "unit" => nil, "preparation" => nil, "optional" => false, "category" => "oils" }
      ])

      recipe = builder.create!(data)

      expect(recipe.recipe_ingredients.first.preparation).to eq("as needed")
    end

    it "defaults servings to 4 when missing" do
      recipe = builder.create!(extracted_recipe_data("servings" => nil))

      expect(recipe.servings).to eq(4)
    end

    it "rolls back everything when the recipe is invalid" do
      expect {
        builder.create!(extracted_recipe_data("title" => nil))
      }.to raise_error(ActiveRecord::RecordInvalid)

      expect(Recipe.count).to eq(0)
      expect(RecipeStep.count).to eq(0)
    end
  end

  describe "#apply!" do
    it "replaces ingredients and steps on an existing recipe" do
      recipe = builder.create!(extracted_recipe_data)

      builder.apply!(recipe, extracted_recipe_data(
        "title" => "Chili for Eight",
        "servings" => 8,
        "steps" => [ { "instruction" => "Do it all in one pot.", "duration_minutes" => nil } ]
      ))
      recipe.reload

      expect(recipe.title).to eq("Chili for Eight")
      expect(recipe.servings).to eq(8)
      expect(recipe.recipe_steps.count).to eq(1)
      expect(recipe.recipe_ingredients.count).to eq(3)
    end

    it "clears fields the revision nulled out" do
      recipe = builder.create!(extracted_recipe_data)

      builder.apply!(recipe, extracted_recipe_data("cook_time_minutes" => nil))

      expect(recipe.reload.cook_time_minutes).to be_nil
    end
  end
end
