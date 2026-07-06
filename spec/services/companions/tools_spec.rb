require 'rails_helper'

RSpec.describe "Companions tools" do
  let(:household) { create(:household) }
  let(:session) { create(:chat_session, household: household) }

  describe Companions::Tools::SearchRecipes do
    let(:tool) { described_class.new(session) }

    it "searches by query" do
      create(:recipe, household: household, title: "Weeknight Chili")
      create(:recipe, household: household, title: "Slow Lamb Ragu")

      result = JSON.parse(tool.execute(query: "chili"))

      expect(result["count"]).to eq(1)
      expect(result["recipes"].first["title"]).to eq("Weeknight Chili")
    end

    it "filters by total time" do
      create(:recipe, household: household, title: "Fast", prep_time_minutes: 5, cook_time_minutes: 10)
      create(:recipe, household: household, title: "Slow", prep_time_minutes: 30, cook_time_minutes: 90)

      result = JSON.parse(tool.execute(max_total_minutes: 20))

      expect(result["recipes"].map { |r| r["title"] }).to eq([ "Fast" ])
    end

    it "filters by tag" do
      tagged = create(:recipe, household: household, title: "Tagged")
      tagged.tags << Tag.create!(name: "vegetarian", category: "dietary")
      create(:recipe, household: household, title: "Untagged")

      result = JSON.parse(tool.execute(tag: "Vegetarian"))

      expect(result["recipes"].map { |r| r["title"] }).to eq([ "Tagged" ])
    end
  end

  describe Companions::Tools::AddToMealPlan do
    let(:tool) { described_class.new(session) }
    let!(:recipe) { create(:recipe, household: household, title: "Chili") }

    it "plans a recipe on a specific date" do
      monday = Date.current.beginning_of_week(:monday)

      result = JSON.parse(tool.execute(recipe_id: recipe.id, date: monday.to_s, meal_type: "lunch"))

      expect(result["planned"]).to eq("Chili")
      meal = PlannedMeal.last
      expect(meal.date).to eq(monday)
      expect(meal.meal_type).to eq("lunch")
    end

    it "finds an open dinner slot without a date" do
      result = JSON.parse(tool.execute(recipe_id: recipe.id))

      expect(result["planned"]).to eq("Chili")
      expect(PlannedMeal.last.meal_type).to eq("dinner")
    end

    it "logs an event message into the chat" do
      expect { tool.execute(recipe_id: recipe.id) }
        .to change { session.chat_messages.where(role: "event").count }.by(1)
    end

    it "reports unknown recipes instead of raising" do
      result = JSON.parse(tool.execute(recipe_id: 424_242))

      expect(result["error"]).to include("424242")
    end

    it "reports invalid dates instead of raising" do
      result = JSON.parse(tool.execute(recipe_id: recipe.id, date: "not-a-date"))

      expect(result["error"]).to include("not-a-date")
    end
  end

  describe Companions::Tools::AddToShoppingList do
    let(:tool) { described_class.new(session) }

    it "adds items to the active list" do
      list = create(:shopping_list, household: household, status: "active")

      result = JSON.parse(tool.execute(items: [
        { "name" => "paper towels" },
        { "name" => "lemons", "quantity" => 3 }
      ]))

      expect(result["added"]).to eq([ "paper towels", "lemons" ])
      expect(list.shopping_items.pluck(:name)).to contain_exactly("paper towels", "lemons")
    end

    it "creates a list when none is in progress" do
      expect { tool.execute(items: [ { "name" => "milk" } ]) }
        .to change(household.shopping_lists, :count).by(1)

      expect(household.shopping_lists.last).to be_active
    end

    it "reports empty input instead of raising" do
      result = JSON.parse(tool.execute(items: []))

      expect(result["error"]).to be_present
    end
  end

  describe Companions::Tools::SaveRecipe do
    let(:tool) { described_class.new(session) }

    it "saves a composed recipe through the builder" do
      result = JSON.parse(tool.execute(recipe: extracted_recipe_data))

      expect(result["saved"]).to eq("Weeknight Chili")
      recipe = household.recipes.find(result["id"])
      expect(recipe.recipe_ingredients.count).to eq(3)
    end

    it "rejects recipes without a title" do
      result = JSON.parse(tool.execute(recipe: { "title" => "" }))

      expect(result["error"]).to be_present
      expect(household.recipes.count).to eq(0)
    end
  end
end
