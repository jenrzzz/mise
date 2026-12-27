require 'rails_helper'

# The pages as a signed-in person meets them.
RSpec.describe "The site", type: :request do
  before do
    cook
    sign_in
  end

  it "reaches every recipe, a page at a time" do
    create_list(:recipe, RecipesController::PER_PAGE + 1, household: household)
    get "/recipes"
    expect(response.body).to include("Page 1 of 2", "page=2")
    get "/recipes", params: { page: 2 }
    expect(response.body).to include("Page 2 of 2")
  end

  it "keeps the search when a filter is added" do
    get "/recipes", params: { q: "chili", quick: true }
    expect(response.body).to include("No recipes found", "/recipes?q=chili")
    expect(response.body).not_to include("No recipes yet")
  end

  it "shows what the chefs are still working on" do
    household.recipe_captures.create!(input: "https://example.com/slow")
    get "/recipes"
    expect(response.body).to include("Saffron&#39;s reading it", "https://example.com/slow")
  end

  it "lists ingredients" do
    create(:ingredient, name: "saffron threads")
    get "/ingredients"
    expect(response.body).to include("saffron threads")
  end

  it "says which day needs a recipe instead of planning nothing" do
    plan = create(:meal_plan, household: household)
    post "/meal_plans/#{plan.id}/planned_meals", params: { planned_meal: { recipe_id: "", date: plan.week_starting, meal_type: "dinner" } }
    expect(plan.planned_meals).to be_empty
    expect(flash[:alert]).to include("Pick a recipe")
  end

  it "deletes a shopping item in place" do
    list = household.shopping_lists.create!(name: "Shop", status: "active")
    item = list.shopping_items.create!(name: "eggs", position: 1)
    delete "/shopping_lists/#{list.id}/shopping_items/#{item.id}", as: :turbo_stream
    expect(response.body).to include("action=\"remove\"", "shopping-progress")
    expect(list.shopping_items.reload).to be_empty
  end

  it "takes today from the browser's time zone" do
    travel_to Time.utc(2026, 12, 28, 3) do # still Sunday evening in Los Angeles
      sign_in
      cookies[:time_zone] = "America/Los_Angeles"
      get "/plan"
      expect(response.body).to include("Week of December 21, 2026")
      cookies[:time_zone] = "Nowhere/Real"
      get "/plan"
      expect(response.body).to include("Week of December 28, 2026")
    end
  end

  it "runs a day's meals from breakfast to snack" do
    plan = create(:meal_plan, household: household)
    %w[snack dinner breakfast lunch].each { |type| plan.planned_meals.create!(date: plan.week_starting, meal_type: type, notes: type) }
    expect(plan.meals_for_date(plan.week_starting).map(&:meal_type)).to eq(PlannedMeal::MEAL_TYPES)
  end
end
