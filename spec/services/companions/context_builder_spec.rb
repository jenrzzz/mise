require 'rails_helper'

RSpec.describe Companions::ContextBuilder do
  let(:household) { create(:household) }

  it "serializes the recipe for recipe sessions" do
    recipe = create(:recipe, household: household, title: "Weeknight Chili")
    session = ChatSession.for_context(household, recipe)

    context = described_class.new(session).build

    expect(context).to include("looking at this recipe")
    expect(context).to include("Weeknight Chili")
  end

  it "serializes the week for meal plan sessions" do
    plan = create(:meal_plan, household: household)
    recipe = create(:recipe, household: household, title: "Tuesday Tacos")
    create(:planned_meal, meal_plan: plan, recipe: recipe, date: plan.week_starting + 1, meal_type: "dinner")
    session = ChatSession.for_context(household, plan)

    context = described_class.new(session).build

    expect(context).to include("meal plan for the week")
    expect(context).to include("Tuesday Tacos")
    expect(context).to include("Tuesday")
  end

  it "gives freeform sessions a kitchen snapshot" do
    create(:recipe, household: household, title: "Pantry Pasta")
    session = ChatSession.for_context(household, nil)

    context = described_class.new(session).build

    expect(context).to include("Recipe collection")
    expect(context).to include("Pantry Pasta")
    expect(context).to include("Nothing planned yet")
  end

  it "falls back to freeform when the context record is gone" do
    session = create(:chat_session, household: household, context_type: "recipe", context_id: 99_999)

    expect(described_class.new(session).build).to include("Recipe collection")
  end
end
