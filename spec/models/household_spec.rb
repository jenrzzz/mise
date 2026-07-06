require "rails_helper"

RSpec.describe Household, type: :model do
  describe "validations" do
    it "requires a name" do
      household = Household.new(name: nil)
      expect(household).not_to be_valid
      expect(household.errors[:name]).to include("can't be blank")
    end

    it "is valid with a name" do
      household = Household.new(name: "Test Household")
      expect(household).to be_valid
    end
  end

  describe "associations" do
    let(:household) { create(:household) }

    it "has many recipes" do
      recipe = create(:recipe, household: household)
      expect(household.recipes).to include(recipe)
    end

    it "destroys associated recipes when destroyed" do
      create(:recipe, household: household)
      expect { household.destroy }.to change(Recipe, :count).by(-1)
    end

    it "has many meal plans" do
      meal_plan = create(:meal_plan, household: household)
      expect(household.meal_plans).to include(meal_plan)
    end

    it "has many shopping lists" do
      shopping_list = create(:shopping_list, household: household)
      expect(household.shopping_lists).to include(shopping_list)
    end
  end
end
