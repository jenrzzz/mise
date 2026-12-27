require 'rails_helper'

RSpec.describe ShoppingListGenerator do
  let(:household) { create(:household) }
  let(:meal_plan) { create(:meal_plan, household: household) }

  let(:onion) { create(:ingredient, name: "yellow onion", category: "produce") }
  let(:beef) { create(:ingredient, name: "ground beef", category: "protein") }

  def plan_recipe(recipe, servings: nil, date: meal_plan.week_starting)
    create(:planned_meal, meal_plan: meal_plan, recipe: recipe, meal_type: "dinner",
                          date: date, servings: servings)
  end

  def recipe_with(household, *ingredient_specs, servings: 4)
    recipe = create(:recipe, household: household, servings: servings)
    ingredient_specs.each_with_index do |(ingredient, quantity, unit), index|
      create(:recipe_ingredient, recipe: recipe, ingredient: ingredient,
             quantity: quantity, unit: unit, preparation: "prepped", position: index + 1)
    end
    recipe
  end

  it "consolidates the same ingredient+unit across recipes" do
    plan_recipe(recipe_with(household, [ onion, 1, "piece" ], [ beef, 1, "lb" ]))
    plan_recipe(recipe_with(household, [ onion, 2, "piece" ]), date: meal_plan.week_starting + 1)

    list = described_class.new(meal_plan).generate!

    onion_item = list.shopping_items.find_by(ingredient: onion)
    expect(list.shopping_items.count).to eq(2)
    expect(onion_item.quantity).to eq(3)
  end

  it "keeps different units as separate lines" do
    plan_recipe(recipe_with(household, [ onion, 1, "piece" ]))
    plan_recipe(recipe_with(household, [ onion, 0.5, "cup" ]), date: meal_plan.week_starting + 1)

    list = described_class.new(meal_plan).generate!

    expect(list.shopping_items.where(ingredient: onion).count).to eq(2)
  end

  it "scales quantities to planned servings" do
    plan_recipe(recipe_with(household, [ beef, 1, "lb" ], servings: 4), servings: 8)

    list = described_class.new(meal_plan).generate!

    expect(list.shopping_items.find_by(ingredient: beef).quantity).to eq(2)
  end

  it "maps ingredient categories to store sections" do
    plan_recipe(recipe_with(household, [ beef, 1, "lb" ], [ onion, 1, "piece" ]))

    list = described_class.new(meal_plan).generate!

    expect(list.shopping_items.find_by(ingredient: beef).store_section).to eq("meat")
    expect(list.shopping_items.find_by(ingredient: onion).store_section).to eq("produce")
  end

  it "notes which recipes need each item" do
    recipe = recipe_with(household, [ beef, 1, "lb" ])
    plan_recipe(recipe)

    list = described_class.new(meal_plan).generate!

    expect(list.shopping_items.find_by(ingredient: beef).notes).to include(recipe.title)
  end

  it "flags items only needed as optional" do
    recipe = create(:recipe, household: household, servings: 4)
    create(:recipe_ingredient, :optional, recipe: recipe, ingredient: onion, quantity: 1, unit: nil, position: 1)
    plan_recipe(recipe)

    list = described_class.new(meal_plan).generate!

    expect(list.shopping_items.find_by(ingredient: onion).notes).to include("optional")
  end

  it "reuses and rebuilds the plan's existing list on regeneration" do
    plan_recipe(recipe_with(household, [ beef, 1, "lb" ]))

    first = described_class.new(meal_plan).generate!
    second = described_class.new(meal_plan).generate!

    expect(second.id).to eq(first.id)
    expect(second.shopping_items.count).to eq(1)
  end

  it "keeps check-offs and people's own additions when rebuilding" do
    plan_recipe(recipe_with(household, [ beef, 1, "lb" ], [ onion, 1, "piece" ]))
    list = described_class.new(meal_plan).generate!
    list.shopping_items.each(&:check!)
    list.shopping_items.create!(name: "paper towels", checked: true, position: 99)

    # Another recipe wants more onion than is in the cart.
    plan_recipe(recipe_with(household, [ onion, 2, "piece" ]), date: meal_plan.week_starting + 1)
    described_class.new(meal_plan).generate!

    checked = list.shopping_items.reload.positioned.map { |item| [ item.display_name, item.checked ] }
    expect(checked).to eq([ [ "yellow onion", false ], [ "ground beef", true ], [ "paper towels", true ] ])
  end

  it "creates the list as active and tied to the household" do
    plan_recipe(recipe_with(household, [ beef, 1, "lb" ]))

    list = described_class.new(meal_plan).generate!

    expect(list).to be_active
    expect(list.household).to eq(household)
    expect(list.meal_plan).to eq(meal_plan)
  end
end
