# Natural-language recipe intake and refinement, backed by the Claude API
# via ruby_llm. All entry points raise RecipeAI::Error subclasses so callers
# can degrade gracefully when the AI layer is unavailable or confused.
module RecipeAI
  Error = Class.new(StandardError)
  NotConfiguredError = Class.new(Error)
  ExtractionError = Class.new(Error)

  def self.model
    AIGateway.model_for(:extractor)
  end

  def self.configured?
    AIGateway.configured?
  end

  def self.chat
    AIGateway.chat(role: :extractor)
  end

  # The Anthropic provider does not natively enforce response schemas, so the
  # model may wrap its JSON in prose or code fences. Accept a Hash (providers
  # that do enforce schemas parse for us) or dig the JSON out of a String.
  def self.parse_content(content)
    return content if content.is_a?(Hash)

    text = content.to_s
    json = text[/\{.*\}/m]
    raise ExtractionError, "The AI response did not contain a recipe" if json.blank?

    JSON.parse(json)
  rescue JSON::ParserError
    raise ExtractionError, "The AI response could not be parsed"
  end
end
