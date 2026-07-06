require 'rails_helper'

RSpec.describe MealPlansController, type: :controller do
  include ActiveSupport::Testing::TimeHelpers
  render_views

  describe "GET #show" do
    it "creates and shows the current week's plan" do
      expect { get :show }.to change(MealPlan, :count).by(1)

      expect(MealPlan.last.week_starting).to eq(Date.current.beginning_of_week(:monday))
      expect(response).to have_http_status(:ok)
    end

    it "shows a specific week" do
      monday = (Date.current + 2.weeks).beginning_of_week(:monday)

      get :show, params: { week: monday.to_s }

      expect(MealPlan.last.week_starting).to eq(monday)
    end

    it "is idempotent for the same week" do
      get :show
      expect { get :show }.not_to change(MealPlan, :count)
    end
  end

  describe "POST #add_recipe" do
    let(:household) { Household.first_or_create!(name: "My Household") }
    let!(:recipe) { create(:recipe, household: household) }

    it "plans the recipe for dinner on the first open day" do
      post :add_recipe, params: { recipe_id: recipe.id }

      meal = PlannedMeal.last
      expect(meal.recipe).to eq(recipe)
      expect(meal.meal_type).to eq("dinner")
      expect(meal.date).to eq(Date.current)
    end

    it "skips days that already have dinner planned" do
      travel_to Date.current.beginning_of_week(:monday) do
        post :add_recipe, params: { recipe_id: recipe.id }
        post :add_recipe, params: { recipe_id: recipe.id }

        expect(PlannedMeal.by_meal_type("dinner").pluck(:date).uniq.size).to eq(2)
      end
    end
  end
end
