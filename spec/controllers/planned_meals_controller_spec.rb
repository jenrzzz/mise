require 'rails_helper'

RSpec.describe PlannedMealsController, type: :controller do
  let(:household) { Household.first_or_create!(name: "My Household") }
  let(:meal_plan) { create(:meal_plan, household: household) }
  let(:recipe) { create(:recipe, household: household) }

  describe "POST #create" do
    it "plans a meal on the given day" do
      expect {
        post :create, params: {
          meal_plan_id: meal_plan.id,
          planned_meal: { recipe_id: recipe.id, date: meal_plan.week_starting, meal_type: "dinner" }
        }
      }.to change(meal_plan.planned_meals, :count).by(1)

      expect(response).to redirect_to(plan_path(week: meal_plan.week_starting))
    end

    it "rejects dates outside the plan week" do
      post :create, params: {
        meal_plan_id: meal_plan.id,
        planned_meal: { recipe_id: recipe.id, date: meal_plan.week_starting + 10, meal_type: "dinner" }
      }

      expect(meal_plan.planned_meals.count).to eq(0)
      expect(flash[:alert]).to be_present
    end
  end

  describe "DELETE #destroy" do
    it "removes the planned meal" do
      meal = create(:planned_meal, meal_plan: meal_plan, recipe: recipe, meal_type: "dinner",
                                   date: meal_plan.week_starting)

      expect {
        delete :destroy, params: { meal_plan_id: meal_plan.id, id: meal.id }
      }.to change(meal_plan.planned_meals, :count).by(-1)
    end
  end
end
