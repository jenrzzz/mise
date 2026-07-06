require 'rails_helper'

RSpec.describe ChatSession do
  let(:household) { create(:household) }

  describe ".for_context" do
    it "finds or creates the freeform session" do
      session = described_class.for_context(household, nil)

      expect(session.context_type).to eq("freeform")
      expect(described_class.for_context(household, nil)).to eq(session)
    end

    it "creates one session per recipe" do
      recipe = create(:recipe, household: household)

      session = described_class.for_context(household, recipe)

      expect(session.context_type).to eq("recipe")
      expect(session.context).to eq(recipe)
      expect(described_class.for_context(household, recipe)).to eq(session)
    end

    it "creates one session per meal plan" do
      plan = create(:meal_plan, household: household)

      session = described_class.for_context(household, plan)

      expect(session.context).to eq(plan)
    end
  end

  describe "#display_title" do
    it "describes each context" do
      recipe = create(:recipe, household: household, title: "Chili")

      expect(described_class.for_context(household, nil).display_title).to eq("Kitchen chat")
      expect(described_class.for_context(household, recipe).display_title).to eq("About Chili")
    end

    it "survives a deleted context record" do
      session = create(:chat_session, household: household, context_type: "recipe", context_id: 99_999)

      expect(session.display_title).to eq("About a recipe")
      expect(session.context).to be_nil
    end
  end
end
