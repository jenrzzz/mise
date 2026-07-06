require "rails_helper"

RSpec.describe Ingredient, type: :model do
  describe "validations" do
    it "requires a name" do
      ingredient = build(:ingredient, name: nil)
      expect(ingredient).not_to be_valid
      expect(ingredient.errors[:name]).to include("can't be blank")
    end

    it "requires a unique name (case insensitive)" do
      create(:ingredient, name: "Chicken")
      ingredient = build(:ingredient, name: "chicken")
      expect(ingredient).not_to be_valid
      expect(ingredient.errors[:name]).to include("has already been taken")
    end

    it "requires a category" do
      ingredient = build(:ingredient, category: nil)
      expect(ingredient).not_to be_valid
      expect(ingredient.errors[:category]).to include("can't be blank")
    end

    it "requires category to be from the allowed list" do
      ingredient = build(:ingredient, category: "invalid")
      expect(ingredient).not_to be_valid
      expect(ingredient.errors[:category]).to include("is not included in the list")
    end

    it "validates shelf_life_days is greater than 0 when present" do
      ingredient = build(:ingredient, shelf_life_days: 0)
      expect(ingredient).not_to be_valid
      expect(ingredient.errors[:shelf_life_days]).to include("must be greater than 0")
    end

    it "allows nil shelf_life_days" do
      ingredient = build(:ingredient, shelf_life_days: nil)
      expect(ingredient).to be_valid
    end
  end

  describe "associations" do
    let(:ingredient) { create(:ingredient) }

    it "has many recipe_ingredients" do
      recipe = create(:recipe)
      ri = create(:recipe_ingredient, recipe: recipe, ingredient: ingredient)
      expect(ingredient.recipe_ingredients).to include(ri)
    end

    it "restricts deletion when used in recipes" do
      recipe = create(:recipe)
      create(:recipe_ingredient, recipe: recipe, ingredient: ingredient)
      expect { ingredient.destroy }.not_to change(Ingredient, :count)
      expect(ingredient.errors[:base]).to include("Cannot delete record because dependent recipe ingredients exist")
    end

    it "has many recipes through recipe_ingredients" do
      recipe = create(:recipe)
      create(:recipe_ingredient, recipe: recipe, ingredient: ingredient)
      expect(ingredient.recipes).to include(recipe)
    end
  end

  describe "scopes" do
    describe ".pantry_staples" do
      it "returns only pantry staples" do
        staple = create(:ingredient, pantry_staple: true)
        non_staple = create(:ingredient, pantry_staple: false)

        expect(described_class.pantry_staples).to include(staple)
        expect(described_class.pantry_staples).not_to include(non_staple)
      end
    end

    describe ".by_category" do
      it "returns ingredients in the specified category" do
        produce = create(:ingredient, category: "produce")
        dairy = create(:ingredient, category: "dairy")

        expect(described_class.by_category("produce")).to include(produce)
        expect(described_class.by_category("produce")).not_to include(dairy)
      end
    end
  end

  describe "#to_s" do
    it "returns the ingredient name" do
      ingredient = build(:ingredient, name: "Chicken")
      expect(ingredient.to_s).to eq("Chicken")
    end
  end
end
