require 'rails_helper'

RSpec.describe AIGateway do
  describe ".model_for" do
    it "falls back to the default model" do
      expect(described_class.model_for(:extractor)).to eq(AIGateway::DEFAULT_MODEL)
    end

    it "honors role-specific env overrides" do
      stub_const("ENV", ENV.to_h.merge("MISE_AI_MODEL_COMPANION" => "claude-opus-4-8"))

      expect(described_class.model_for(:companion)).to eq("claude-opus-4-8")
      expect(described_class.model_for(:extractor)).to eq(AIGateway::DEFAULT_MODEL)
    end

    it "honors the global override for unknown roles" do
      stub_const("ENV", ENV.to_h.merge("MISE_AI_MODEL" => "claude-haiku-4-5"))

      expect(described_class.model_for(:whatever)).to eq("claude-haiku-4-5")
    end
  end

  describe ".record_usage!" do
    it "sums assistant tokens into one ledger row" do
      household = create(:household)
      chat = RecipeAIHelpers::FakeChat.new("hello")
      chat.ask("hi")
      chat.ask("again")

      event = described_class.record_usage!(chat: chat, role: :companion, ref: "chat_session/1", household: household)

      expect(event.input_tokens).to eq(200)
      expect(event.output_tokens).to eq(100)
      expect(event.role).to eq("companion")
      expect(event.household).to eq(household)
    end

    it "never raises" do
      expect(described_class.record_usage!(chat: Object.new, role: :companion)).to be_nil
    end
  end
end
