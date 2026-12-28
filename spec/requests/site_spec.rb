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

  describe "cooking several recipes at once" do
    let!(:roast) { create(:recipe, :with_steps, household: household, title: "Sunday Roast", total_time_minutes: 90) }
    let!(:greens) { create(:recipe, household: household, title: "Garlicky Greens", total_time_minutes: 15) }
    let!(:rice) { create(:recipe, household: household, title: "Plain Rice", prep_time_minutes: nil, cook_time_minutes: nil) }

    it "lays them out together, longest first" do
      get cook_path(recipes: "#{greens.id},#{roast.id},#{rice.id}")
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Cooking together", "Start first", "1 hr 15 min later", "No time written down for Plain Rice")
      expect(response.body.index("Start first")).to be < response.body.index("1 hr 15 min later")
      expect(response.body.scan('data-cook-target="dish"').size).to eq(3)
    end

    it "adds a dish and leaves out what isn't the household's" do
      theirs = create(:recipe, household: create(:household, name: "Next Door"), title: "Secret Sauce")
      get cook_path(recipes: roast.id, add: greens.id)
      expect(response).to redirect_to(cook_path(recipes: "#{roast.id},#{greens.id}"))

      get cook_path(recipes: "#{roast.id},#{theirs.id},nonsense")
      expect(response.body).to include("Sunday Roast")
      expect(response.body).not_to include("Secret Sauce")
    end

    it "starts empty, with something to pick" do
      get cook_path
      expect(response.body).to include("Pick a recipe…", "Garlicky Greens")
    end

    it "is offered for a meal with more than one recipe" do
      plan = create(:meal_plan, household: household, week_starting: Date.current.beginning_of_week(:monday))
      plan.planned_meals.create!(recipe: roast, date: plan.week_starting, meal_type: "dinner")
      get plan_path
      expect(response.body).not_to include("together")

      plan.planned_meals.create!(recipe: greens, date: plan.week_starting, meal_type: "dinner")
      get plan_path
      expect(response.body).to include("Cook dinner together (2)", CGI.escapeHTML(cook_path(recipes: "#{roast.id},#{greens.id}")))
    end
  end

  it "runs a day's meals from breakfast to snack" do
    plan = create(:meal_plan, household: household)
    %w[snack dinner breakfast lunch].each { |type| plan.planned_meals.create!(date: plan.week_starting, meal_type: type, notes: type) }
    expect(plan.meals_for_date(plan.week_starting).map(&:meal_type)).to eq(PlannedMeal::MEAL_TYPES)
  end
end
