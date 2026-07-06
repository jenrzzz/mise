require "rails_helper"

RSpec.describe RecipeStep, type: :model do
  describe "validations" do
    it "requires instruction" do
      step = build(:recipe_step, instruction: nil)
      expect(step).not_to be_valid
      expect(step.errors[:instruction]).to include("can't be blank")
    end

    it "auto-assigns position when nil" do
      recipe = create(:recipe)
      step = recipe.recipe_steps.build(instruction: "Test", position: nil)
      step.valid?
      expect(step.position).to eq(1) # Auto-assigned by Positionable concern
    end

    it "requires unique position per recipe" do
      recipe = create(:recipe)
      create(:recipe_step, recipe: recipe, position: 1)

      duplicate = build(:recipe_step, recipe: recipe, position: 1)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:position]).to include("has already been taken")
    end

    it "validates duration_minutes is positive when present" do
      step = build(:recipe_step, duration_minutes: 0)
      expect(step).not_to be_valid
      expect(step.errors[:duration_minutes]).to include("must be greater than 0")
    end

    it "allows nil duration_minutes" do
      step = build(:recipe_step, duration_minutes: nil)
      expect(step).to be_valid
    end
  end

  describe "associations" do
    it "belongs to a recipe" do
      step = create(:recipe_step)
      expect(step.recipe).to be_a(Recipe)
    end
  end

  describe "#has_timer?" do
    it "returns true when duration_minutes is set" do
      step = build(:recipe_step, duration_minutes: 10)
      expect(step.has_timer?).to be true
    end

    it "returns false when duration_minutes is nil" do
      step = build(:recipe_step, duration_minutes: nil)
      expect(step.has_timer?).to be false
    end
  end

  describe "auto-positioning" do
    it "sets position automatically on create" do
      recipe = create(:recipe)
      step1 = create(:recipe_step, recipe: recipe, position: nil)
      step2 = create(:recipe_step, recipe: recipe, position: nil)

      expect(step1.position).to eq(1)
      expect(step2.position).to eq(2)
    end
  end
end
