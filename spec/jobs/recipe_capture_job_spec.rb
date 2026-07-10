require 'rails_helper'

RSpec.describe RecipeCaptureJob, type: :job do
  let(:household) { Household.first_or_create!(name: "My Household") }
  let(:capture) { household.recipe_captures.create!(input: "mom's chili: brown a pound of beef...") }

  it "creates the recipe, marks the capture completed, and broadcasts a refresh" do
    stub_recipe_ai!(extracted_recipe_data)
    expect(Turbo::StreamsChannel).to receive(:broadcast_refresh_to).with(capture)

    expect { described_class.perform_now(capture.id) }.to change(Recipe, :count).by(1)

    capture.reload
    expect(capture).to be_completed
    expect(capture.recipe).to eq(Recipe.last)
  end

  it "marks the capture failed with a friendly message when extraction fails" do
    stub_recipe_ai!("no json here")
    expect(Turbo::StreamsChannel).to receive(:broadcast_refresh_to).with(capture)

    expect { described_class.perform_now(capture.id) }.not_to change(Recipe, :count)

    capture.reload
    expect(capture).to be_failed
    expect(capture.error_message).to be_present
    expect(capture.recipe).to be_nil
  end

  it "leaves already-resolved captures alone" do
    capture.update!(status: "failed", error_message: "old news")

    expect(RecipeAI::Extractor).not_to receive(:new)
    described_class.perform_now(capture.id)

    expect(capture.reload.error_message).to eq("old news")
  end
end
