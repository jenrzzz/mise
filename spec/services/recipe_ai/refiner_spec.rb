require 'rails_helper'

RSpec.describe RecipeAI::Refiner do
  let(:household) { create(:household) }
  let(:recipe) { RecipeAI::Builder.new(household).create!(extracted_recipe_data) }
  let(:refiner) { described_class.new }

  it "raises NotConfiguredError without an API key" do
    allow(RecipeAI).to receive(:configured?).and_return(false)

    expect { refiner.refine!(recipe, "double it") }.to raise_error(RecipeAI::NotConfiguredError)
  end

  it "raises on a blank instruction" do
    allow(RecipeAI).to receive(:configured?).and_return(true)

    expect { refiner.refine!(recipe, " ") }.to raise_error(RecipeAI::ExtractionError, /what to change/i)
  end

  it "applies the revised recipe and returns the change summary" do
    stub_recipe_ai!(extracted_recipe_data(
      "servings" => 8,
      "change_summary" => "Doubled the recipe to serve 8."
    ))

    summary = refiner.refine!(recipe, "double it")

    expect(summary).to eq("Doubled the recipe to serve 8.")
    expect(recipe.reload.servings).to eq(8)
  end

  it "sends the current recipe and the instruction to the model" do
    fake = stub_recipe_ai!(extracted_recipe_data("change_summary" => "ok"))

    refiner.refine!(recipe, "make it dairy-free")

    expect(fake.asked).to include("Weeknight Chili")
    expect(fake.asked).to include("make it dairy-free")
  end

  it "falls back to a generic summary when none is returned" do
    stub_recipe_ai!(extracted_recipe_data)

    expect(refiner.refine!(recipe, "double it")).to eq("Recipe updated")
  end
end
