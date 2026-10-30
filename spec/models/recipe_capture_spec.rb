require "rails_helper"

RSpec.describe RecipeCapture, type: :model do
  describe ".failure_message_for" do
    it "uses the message for a RecipeAI::Error" do
      error = RecipeAI::ExtractionError.new("That didn't look like a recipe")

      expect(described_class.failure_message_for(error)).to eq("That didn't look like a recipe")
    end

    it "explains invalid records" do
      recipe = build(:recipe, title: nil)
      recipe.valid?
      error = ActiveRecord::RecordInvalid.new(recipe)

      expect(described_class.failure_message_for(error)).to include("didn't hold together")
    end

    it "surfaces the provider's real error message for a RubyLLM::Error, not just the class name" do
      error = RubyLLM::BadRequestError.new("schema must set additionalProperties: false on every object")

      message = described_class.failure_message_for(error)

      expect(message).to include("BadRequestError")
      expect(message).to include("schema must set additionalProperties: false on every object")
    end

    it "falls back to the class name for an unrecognized error" do
      error = StandardError.new("boom")

      expect(described_class.failure_message_for(error)).to eq("The AI service hit a snag (StandardError). Give it another try in a moment.")
    end
  end
end
