require "rails_helper"

RSpec.describe Recipe, type: :model do
  describe "validations" do
    it "requires a title" do
      recipe = build(:recipe, title: nil)
      expect(recipe).not_to be_valid
      expect(recipe.errors[:title]).to include("can't be blank")
    end

    it "requires servings" do
      recipe = build(:recipe, servings: nil)
      expect(recipe).not_to be_valid
      expect(recipe.errors[:servings]).to include("can't be blank")
    end

    it "requires servings to be greater than 0" do
      recipe = build(:recipe, servings: 0)
      expect(recipe).not_to be_valid
      expect(recipe.errors[:servings]).to include("must be greater than 0")
    end

    it "validates prep_time_minutes is non-negative when present" do
      recipe = build(:recipe, prep_time_minutes: -1)
      expect(recipe).not_to be_valid
      expect(recipe.errors[:prep_time_minutes]).to include("must be greater than or equal to 0")
    end

    it "validates cook_time_minutes is non-negative when present" do
      recipe = build(:recipe, cook_time_minutes: -1)
      expect(recipe).not_to be_valid
      expect(recipe.errors[:cook_time_minutes]).to include("must be greater than or equal to 0")
    end

    it "validates total_time_minutes is non-negative when present" do
      recipe = build(:recipe, total_time_minutes: -1)
      expect(recipe).not_to be_valid
      expect(recipe.errors[:total_time_minutes]).to include("must be greater than or equal to 0")
    end

    it "allows nil time values" do
      recipe = build(:recipe, prep_time_minutes: nil, cook_time_minutes: nil, total_time_minutes: nil)
      expect(recipe).to be_valid
    end
  end

  describe "associations" do
    let(:recipe) { create(:recipe) }

    it "belongs to a household" do
      expect(recipe.household).to be_a(Household)
    end

    it "has many recipe_ingredients" do
      ri = create(:recipe_ingredient, recipe: recipe)
      expect(recipe.recipe_ingredients).to include(ri)
    end

    it "destroys associated recipe_ingredients when destroyed" do
      create(:recipe_ingredient, recipe: recipe)
      expect { recipe.destroy }.to change(RecipeIngredient, :count).by(-1)
    end

    it "has many ingredients through recipe_ingredients" do
      ingredient = create(:ingredient)
      create(:recipe_ingredient, recipe: recipe, ingredient: ingredient)
      expect(recipe.ingredients).to include(ingredient)
    end

    it "has many recipe_steps" do
      step = create(:recipe_step, recipe: recipe)
      expect(recipe.recipe_steps).to include(step)
    end

    it "has many recipe_tags" do
      tag = create(:tag)
      rt = create(:recipe_tag, recipe: recipe, tag: tag)
      expect(recipe.recipe_tags).to include(rt)
    end

    it "has many tags through recipe_tags" do
      tag = create(:tag)
      create(:recipe_tag, recipe: recipe, tag: tag)
      expect(recipe.tags).to include(tag)
    end

    it "nullifies planned_meals when destroyed" do
      meal_plan = create(:meal_plan)
      planned_meal = create(:planned_meal, meal_plan: meal_plan, recipe: recipe)
      recipe.destroy
      expect(planned_meal.reload.recipe_id).to be_nil
    end
  end

  describe "#total_time" do
    context "when total_time_minutes is set" do
      it "returns total_time_minutes" do
        recipe = build(:recipe, total_time_minutes: 120, prep_time_minutes: 30, cook_time_minutes: 45)
        expect(recipe.total_time).to eq(120)
      end
    end

    context "when total_time_minutes is not set" do
      it "returns sum of prep and cook times" do
        recipe = build(:recipe, total_time_minutes: nil, prep_time_minutes: 30, cook_time_minutes: 45)
        expect(recipe.total_time).to eq(75)
      end

      it "handles nil prep time" do
        recipe = build(:recipe, total_time_minutes: nil, prep_time_minutes: nil, cook_time_minutes: 45)
        expect(recipe.total_time).to eq(45)
      end

      it "handles nil cook time" do
        recipe = build(:recipe, total_time_minutes: nil, prep_time_minutes: 30, cook_time_minutes: nil)
        expect(recipe.total_time).to eq(30)
      end

      it "returns 0 when both are nil" do
        recipe = build(:recipe, total_time_minutes: nil, prep_time_minutes: nil, cook_time_minutes: nil)
        expect(recipe.total_time).to eq(0)
      end
    end
  end

  describe "scopes" do
    describe ".with_tag" do
      it "returns recipes with the specified tag" do
        tag = create(:tag)
        recipe_with_tag = create(:recipe)
        create(:recipe_tag, recipe: recipe_with_tag, tag: tag)
        recipe_without_tag = create(:recipe)

        expect(described_class.with_tag(tag)).to include(recipe_with_tag)
        expect(described_class.with_tag(tag)).not_to include(recipe_without_tag)
      end
    end

    describe ".with_ingredient" do
      it "returns recipes with the specified ingredient" do
        ingredient = create(:ingredient)
        recipe_with = create(:recipe)
        create(:recipe_ingredient, recipe: recipe_with, ingredient: ingredient)
        recipe_without = create(:recipe)

        expect(described_class.with_ingredient(ingredient)).to include(recipe_with)
        expect(described_class.with_ingredient(ingredient)).not_to include(recipe_without)
      end
    end
  end

  describe "#to_s" do
    it "returns the recipe title" do
      recipe = build(:recipe, title: "Pasta Carbonara")
      expect(recipe.to_s).to eq("Pasta Carbonara")
    end
  end
end
