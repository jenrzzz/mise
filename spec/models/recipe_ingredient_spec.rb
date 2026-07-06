require "rails_helper"

RSpec.describe RecipeIngredient, type: :model do
  describe "validations" do
    it "auto-assigns position when nil" do
      recipe = create(:recipe)
      ri = recipe.recipe_ingredients.build(ingredient: create(:ingredient), quantity: 1, position: nil)
      ri.valid?
      expect(ri.position).to eq(1) # Auto-assigned by Positionable concern
    end

    it "requires unique position per recipe" do
      recipe = create(:recipe)
      create(:recipe_ingredient, recipe: recipe, position: 1)

      duplicate = build(:recipe_ingredient, recipe: recipe, position: 1)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:position]).to include("has already been taken")
    end

    it "allows same position on different recipes" do
      create(:recipe_ingredient, position: 1)
      ri = build(:recipe_ingredient, position: 1)
      expect(ri).to be_valid
    end

    describe "quantity_or_preparation_present" do
      it "is valid with quantity" do
        ri = build(:recipe_ingredient, quantity: 2, preparation: nil)
        expect(ri).to be_valid
      end

      it "is valid with preparation" do
        ri = build(:recipe_ingredient, quantity: nil, preparation: "to taste")
        expect(ri).to be_valid
      end

      it "is valid with both" do
        ri = build(:recipe_ingredient, quantity: 2, preparation: "diced")
        expect(ri).to be_valid
      end

      it "is invalid without either" do
        ri = build(:recipe_ingredient, quantity: nil, preparation: nil)
        expect(ri).not_to be_valid
        expect(ri.errors[:base]).to include("must have either a quantity or a preparation note")
      end
    end
  end

  describe "associations" do
    it "belongs to a recipe" do
      ri = create(:recipe_ingredient)
      expect(ri.recipe).to be_a(Recipe)
    end

    it "belongs to an ingredient" do
      ri = create(:recipe_ingredient)
      expect(ri.ingredient).to be_a(Ingredient)
    end
  end

  describe "scopes" do
    let(:recipe) { create(:recipe) }

    describe ".required" do
      it "returns non-optional ingredients" do
        required = create(:recipe_ingredient, recipe: recipe, optional: false)
        optional = create(:recipe_ingredient, recipe: recipe, optional: true)

        expect(described_class.required).to include(required)
        expect(described_class.required).not_to include(optional)
      end
    end

    describe ".optional" do
      it "returns optional ingredients" do
        required = create(:recipe_ingredient, recipe: recipe, optional: false)
        optional = create(:recipe_ingredient, recipe: recipe, optional: true)

        expect(described_class.optional).to include(optional)
        expect(described_class.optional).not_to include(required)
      end
    end
  end

  describe "#display_text" do
    let(:ingredient) { create(:ingredient, name: "Chicken breast") }

    it "displays full ingredient line" do
      ri = build(:recipe_ingredient, ingredient: ingredient, quantity: 2, unit: "lb", preparation: "diced")
      expect(ri.display_text).to eq("2 lb Chicken breast (diced)")
    end

    it "handles optional ingredients" do
      ri = build(:recipe_ingredient, ingredient: ingredient, quantity: 1, unit: "cup", preparation: nil, optional: true)
      expect(ri.display_text).to eq("1 cup Chicken breast (optional)")
    end

    it "handles ingredients without quantity" do
      ri = build(:recipe_ingredient, ingredient: ingredient, quantity: nil, unit: nil, preparation: "to taste")
      expect(ri.display_text).to eq("Chicken breast (to taste)")
    end
  end

  describe "auto-positioning" do
    it "sets position automatically on create" do
      recipe = create(:recipe)
      ri1 = create(:recipe_ingredient, recipe: recipe, position: nil)
      ri2 = create(:recipe_ingredient, recipe: recipe, position: nil)

      expect(ri1.position).to eq(1)
      expect(ri2.position).to eq(2)
    end
  end
end
