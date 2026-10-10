# mise's one door to LLM providers, shaped after hob's gateway plane
# (~/Source/hob/DESIGN.md): surfaces ask for a model *role*, not a model id,
# and every call lands in the ai_usage_events ledger. When hob exists, this
# module becomes a thin wrapper over the hob client.
module AIGateway
  DEFAULT_MODEL = "claude-sonnet-5".freeze

  # Role -> env override. All roles fall back to MISE_AI_MODEL, then the default.
  ROLE_ENV = {
    extractor: "MISE_AI_MODEL_EXTRACTOR",
    companion: "MISE_AI_MODEL_COMPANION"
  }.freeze

  def self.model_for(role)
    ENV[ROLE_ENV.fetch(role, "")].presence ||
      ENV["MISE_AI_MODEL"].presence ||
      DEFAULT_MODEL
  end

  def self.configured?
    RubyLLM.config.anthropic_api_key.present?
  end

  def self.chat(role:)
    RubyLLM.chat(model: model_for(role), provider: :anthropic, assume_model_exists: true)
  end

  # Sums token usage across the turn's assistant messages (tool loops produce
  # several) and writes one ledger row. Never raises: the ledger must not be
  # able to break the feature it's metering.
  def self.record_usage!(chat:, role:, ref: nil, household: nil)
    assistant_messages = chat.messages.select { |m| m.role == :assistant }

    AIUsageEvent.create!(
      household: household,
      role: role.to_s,
      model: model_for(role),
      input_tokens: assistant_messages.sum { |m| m.tokens&.input.to_i },
      output_tokens: assistant_messages.sum { |m| m.tokens&.output.to_i },
      ref: ref
    )
  rescue StandardError => e
    Rails.logger.warn("AIGateway usage recording failed: #{e.message}")
    nil
  end
end
