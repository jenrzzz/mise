require "rails_helper"

RSpec.describe RecipeAI::RecipeSchema do
  # Anthropic's native structured outputs (what ruby_llm's with_schema sends
  # as output_config/json_schema) reject any object that omits
  # additionalProperties: false with a 400 BadRequestError — regardless of
  # the input, which is why a missing flag anywhere in the tree breaks every
  # extraction identically.
  def each_object_schema(schema, &block)
    return unless schema.is_a?(Hash)

    block.call(schema) if schema[:type] == "object" || schema["type"] == "object"

    (schema[:properties] || schema["properties"] || {}).each_value { |prop| each_object_schema(prop, &block) }
    each_object_schema(schema[:items] || schema["items"], &block) if schema[:items] || schema["items"]
  end

  it "sets additionalProperties: false on every object in the schema" do
    object_schemas = []
    each_object_schema(described_class::JSON_SCHEMA) { |object_schema| object_schemas << object_schema }

    expect(object_schemas).not_to be_empty
    expect(object_schemas).to all(include(additionalProperties: false))
  end
end
