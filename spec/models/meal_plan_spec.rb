require "rails_helper"

RSpec.describe MealPlan, type: :model do
  describe "validations" do
    it "requires week_starting" do
      meal_plan = build(:meal_plan, week_starting: nil)
      expect(meal_plan).not_to be_valid
      expect(meal_plan.errors[:week_starting]).to include("can't be blank")
    end

    it "requires unique week_starting per household" do
      household = create(:household)
      monday = Date.current.beginning_of_week(:monday)
      create(:meal_plan, household: household, week_starting: monday)

      duplicate = build(:meal_plan, household: household, week_starting: monday)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:week_starting]).to include("has already been taken")
    end

    it "allows same week_starting for different households" do
      monday = Date.current.beginning_of_week(:monday)
      create(:meal_plan, week_starting: monday)
      meal_plan = build(:meal_plan, week_starting: monday)
      expect(meal_plan).to be_valid
    end

    describe "week_starting_is_monday" do
      it "is valid when week_starting is a Monday" do
        meal_plan = build(:meal_plan, week_starting: Date.parse("2026-01-26")) # Monday
        expect(meal_plan).to be_valid
      end

      it "is invalid when week_starting is not a Monday" do
        meal_plan = build(:meal_plan, week_starting: Date.parse("2026-01-27")) # Tuesday
        expect(meal_plan).not_to be_valid
        expect(meal_plan.errors[:week_starting]).to include("must be a Monday")
      end
    end
  end

  describe "associations" do
    let(:meal_plan) { create(:meal_plan) }

    it "belongs to a household" do
      expect(meal_plan.household).to be_a(Household)
    end

    it "has many planned_meals" do
      planned_meal = create(:planned_meal, meal_plan: meal_plan)
      expect(meal_plan.planned_meals).to include(planned_meal)
    end

    it "destroys associated planned_meals when destroyed" do
      create(:planned_meal, meal_plan: meal_plan)
      expect { meal_plan.destroy }.to change(PlannedMeal, :count).by(-1)
    end

    it "has many recipes through planned_meals" do
      recipe = create(:recipe)
      create(:planned_meal, meal_plan: meal_plan, recipe: recipe)
      expect(meal_plan.recipes).to include(recipe)
    end

    it "nullifies shopping_lists when destroyed" do
      shopping_list = create(:shopping_list, meal_plan: meal_plan)
      meal_plan.destroy
      expect(shopping_list.reload.meal_plan_id).to be_nil
    end
  end

  describe "#week_ending" do
    it "returns the Sunday of the week" do
      meal_plan = build(:meal_plan, week_starting: Date.parse("2026-01-26"))
      expect(meal_plan.week_ending).to eq(Date.parse("2026-02-01"))
    end
  end

  describe "#week_range" do
    it "returns a range from Monday to Sunday" do
      meal_plan = build(:meal_plan, week_starting: Date.parse("2026-01-26"))
      expect(meal_plan.week_range).to eq(Date.parse("2026-01-26")..Date.parse("2026-02-01"))
    end
  end

  describe "#meals_for_date" do
    it "returns meals for the given date" do
      meal_plan = create(:meal_plan)
      meal_on_date = create(:planned_meal, meal_plan: meal_plan, date: meal_plan.week_starting)
      meal_other_date = create(:planned_meal, meal_plan: meal_plan, date: meal_plan.week_starting + 1.day)

      expect(meal_plan.meals_for_date(meal_plan.week_starting)).to include(meal_on_date)
      expect(meal_plan.meals_for_date(meal_plan.week_starting)).not_to include(meal_other_date)
    end
  end

  describe "#to_s" do
    it "returns formatted week description" do
      meal_plan = build(:meal_plan, week_starting: Date.parse("2026-01-26"))
      expect(meal_plan.to_s).to eq("Week of January 26, 2026")
    end
  end

  describe "scopes" do
    describe ".for_week" do
      it "finds meal plan for a given date's week" do
        monday = Date.current.beginning_of_week(:monday)
        meal_plan = create(:meal_plan, week_starting: monday)

        expect(described_class.for_week(monday + 3.days)).to include(meal_plan)
      end
    end

    describe ".current" do
      it "returns meal plan for current week" do
        monday = Date.current.beginning_of_week(:monday)
        current = create(:meal_plan, week_starting: monday)
        next_week = create(:meal_plan, week_starting: monday + 1.week)

        expect(described_class.current).to include(current)
        expect(described_class.current).not_to include(next_week)
      end
    end

    describe ".upcoming" do
      it "returns meal plans for current and future weeks" do
        monday = Date.current.beginning_of_week(:monday)
        current = create(:meal_plan, week_starting: monday)
        next_week = create(:meal_plan, week_starting: monday + 1.week)
        past = create(:meal_plan, week_starting: monday - 1.week)

        expect(described_class.upcoming).to include(current)
        expect(described_class.upcoming).to include(next_week)
        expect(described_class.upcoming).not_to include(past)
      end
    end
  end
end
