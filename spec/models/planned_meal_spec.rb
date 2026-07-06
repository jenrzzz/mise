require "rails_helper"

RSpec.describe PlannedMeal, type: :model do
  describe "validations" do
    it "requires date" do
      planned_meal = build(:planned_meal, date: nil)
      expect(planned_meal).not_to be_valid
      expect(planned_meal.errors[:date]).to include("can't be blank")
    end

    it "requires meal_type" do
      planned_meal = build(:planned_meal, meal_type: nil)
      expect(planned_meal).not_to be_valid
      expect(planned_meal.errors[:meal_type]).to include("can't be blank")
    end

    it "requires meal_type to be from allowed list" do
      planned_meal = build(:planned_meal, meal_type: "invalid")
      expect(planned_meal).not_to be_valid
      expect(planned_meal.errors[:meal_type]).to include("is not included in the list")
    end

    it "validates servings is positive when present" do
      planned_meal = build(:planned_meal, servings: 0)
      expect(planned_meal).not_to be_valid
      expect(planned_meal.errors[:servings]).to include("must be greater than 0")
    end

    it "allows nil servings" do
      planned_meal = build(:planned_meal, servings: nil)
      expect(planned_meal).to be_valid
    end

    describe "date_within_meal_plan_week" do
      let(:meal_plan) { create(:meal_plan, week_starting: Date.parse("2026-01-26")) }

      it "is valid when date is within the week" do
        planned_meal = build(:planned_meal, meal_plan: meal_plan, date: Date.parse("2026-01-28"))
        expect(planned_meal).to be_valid
      end

      it "is invalid when date is before the week" do
        planned_meal = build(:planned_meal, meal_plan: meal_plan, date: Date.parse("2026-01-25"))
        expect(planned_meal).not_to be_valid
        expect(planned_meal.errors[:date]).to include("must be within the meal plan week (2026-01-26 - 2026-02-01)")
      end

      it "is invalid when date is after the week" do
        planned_meal = build(:planned_meal, meal_plan: meal_plan, date: Date.parse("2026-02-02"))
        expect(planned_meal).not_to be_valid
      end
    end
  end

  describe "associations" do
    it "belongs to a meal_plan" do
      planned_meal = create(:planned_meal)
      expect(planned_meal.meal_plan).to be_a(MealPlan)
    end

    it "optionally belongs to a recipe" do
      planned_meal = create(:planned_meal, recipe: nil)
      expect(planned_meal).to be_valid
      expect(planned_meal.recipe).to be_nil
    end
  end

  describe "scopes" do
    let(:meal_plan) { create(:meal_plan) }

    describe ".for_date" do
      it "returns meals for the given date" do
        meal_on_date = create(:planned_meal, meal_plan: meal_plan, date: meal_plan.week_starting)
        meal_other_date = create(:planned_meal, meal_plan: meal_plan, date: meal_plan.week_starting + 1.day)

        expect(described_class.for_date(meal_plan.week_starting)).to include(meal_on_date)
        expect(described_class.for_date(meal_plan.week_starting)).not_to include(meal_other_date)
      end
    end

    describe ".by_meal_type" do
      it "returns meals of the specified type" do
        breakfast = create(:planned_meal, meal_plan: meal_plan, meal_type: "breakfast")
        dinner = create(:planned_meal, meal_plan: meal_plan, meal_type: "dinner")

        expect(described_class.by_meal_type("breakfast")).to include(breakfast)
        expect(described_class.by_meal_type("breakfast")).not_to include(dinner)
      end
    end

    describe ".with_recipe" do
      it "returns meals with a recipe" do
        with_recipe = create(:planned_meal, meal_plan: meal_plan)
        without_recipe = create(:planned_meal, meal_plan: meal_plan, recipe: nil, notes: "Leftovers")

        expect(described_class.with_recipe).to include(with_recipe)
        expect(described_class.with_recipe).not_to include(without_recipe)
      end
    end
  end

  describe "#effective_servings" do
    it "returns servings override when set" do
      planned_meal = build(:planned_meal, servings: 6)
      expect(planned_meal.effective_servings).to eq(6)
    end

    it "returns recipe servings when no override" do
      recipe = build(:recipe, servings: 4)
      planned_meal = build(:planned_meal, recipe: recipe, servings: nil)
      expect(planned_meal.effective_servings).to eq(4)
    end

    it "returns nil when no servings and no recipe" do
      planned_meal = build(:planned_meal, recipe: nil, servings: nil)
      expect(planned_meal.effective_servings).to be_nil
    end
  end

  describe "#has_recipe?" do
    it "returns true when recipe is present" do
      planned_meal = build(:planned_meal)
      expect(planned_meal.has_recipe?).to be true
    end

    it "returns false when no recipe" do
      planned_meal = build(:planned_meal, recipe: nil)
      expect(planned_meal.has_recipe?).to be false
    end
  end

  describe "#display_name" do
    it "returns recipe title when recipe is present" do
      recipe = build(:recipe, title: "Pasta Carbonara")
      planned_meal = build(:planned_meal, recipe: recipe)
      expect(planned_meal.display_name).to eq("Pasta Carbonara")
    end

    it "returns notes when no recipe but notes present" do
      planned_meal = build(:planned_meal, recipe: nil, notes: "Leftovers from Monday")
      expect(planned_meal.display_name).to eq("Leftovers from Monday")
    end

    it "returns 'Unplanned' when no recipe and no notes" do
      planned_meal = build(:planned_meal, recipe: nil, notes: nil)
      expect(planned_meal.display_name).to eq("Unplanned")
    end
  end

  describe "#leftovers?" do
    it "returns true when notes mention leftovers" do
      planned_meal = build(:planned_meal, recipe: nil, notes: "Leftover pasta")
      expect(planned_meal.leftovers?).to be true
    end

    it "returns false when recipe is present" do
      planned_meal = build(:planned_meal, notes: "Made with leftovers")
      expect(planned_meal.leftovers?).to be false
    end
  end

  describe "#eating_out?" do
    it "returns true when notes mention eating out" do
      planned_meal = build(:planned_meal, recipe: nil, notes: "Eating out at Italian place")
      expect(planned_meal.eating_out?).to be true
    end

    it "returns true when notes mention restaurant" do
      planned_meal = build(:planned_meal, recipe: nil, notes: "Restaurant date night")
      expect(planned_meal.eating_out?).to be true
    end
  end
end
