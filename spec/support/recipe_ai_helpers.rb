module RecipeAIHelpers
  FakeMessage = Struct.new(:role, :content, :tokens)

  # A minimal chainable stand-in for a RubyLLM::Chat, with just enough surface
  # for the extractor (schema), the companions responder (tools, streaming,
  # history replay), and the usage ledger (messages with token counts).
  class FakeChat
    attr_reader :asked, :tools, :instructions, :messages

    def initialize(response_content)
      @response_content = response_content
      @tools = []
      @messages = []
    end

    def with_instructions(instructions, **)
      @instructions = instructions
      self
    end

    def with_schema(*) = self

    def with_tool(tool)
      @tools << tool
      self
    end

    def with_tools(*tools, **)
      @tools.concat(tools.flatten.compact)
      self
    end

    def add_message(attrs)
      @messages << FakeMessage.new(attrs[:role], attrs[:content], nil)
      self
    end

    def ask(message, &block)
      @asked = message

      if block && @response_content.is_a?(String)
        midpoint = @response_content.length / 2
        [ @response_content[0...midpoint], @response_content[midpoint..] ].each do |part|
          block.call(FakeMessage.new(:assistant, part, nil)) if part.present?
        end
      end

      response = FakeMessage.new(:assistant, @response_content, RubyLLM::Tokens.new(input: 100, output: 50))
      @messages << response
      response
    end
  end

  def stub_ai_gateway!(response_content)
    fake = FakeChat.new(response_content)
    allow(AIGateway).to receive(:configured?).and_return(true)
    allow(AIGateway).to receive(:chat).and_return(fake)
    fake
  end

  def stub_recipe_ai!(response_content)
    fake = FakeChat.new(response_content)
    allow(RecipeAI).to receive(:configured?).and_return(true)
    allow(RecipeAI).to receive(:chat).and_return(fake)
    fake
  end

  def extracted_recipe_data(overrides = {})
    {
      "title" => "Weeknight Chili",
      "description" => "A cozy one-pot chili.",
      "servings" => 4,
      "prep_time_minutes" => 10,
      "cook_time_minutes" => 30,
      "source_notes" => nil,
      "change_summary" => nil,
      "ingredients" => [
        { "name" => "ground beef", "quantity" => 1, "unit" => "lb", "preparation" => nil, "optional" => false, "category" => "protein" },
        { "name" => "yellow onion", "quantity" => 1, "unit" => nil, "preparation" => "diced", "optional" => false, "category" => "produce" },
        { "name" => "salt", "quantity" => nil, "unit" => nil, "preparation" => "to taste", "optional" => false, "category" => "spices" }
      ],
      "steps" => [
        { "instruction" => "Brown the beef with the onion.", "duration_minutes" => 8 },
        { "instruction" => "Add everything else and simmer.", "duration_minutes" => 30 }
      ],
      "tags" => [
        { "name" => "weeknight", "category" => "effort" },
        { "name" => "american", "category" => "cuisine" }
      ]
    }.merge(overrides)
  end
end

RSpec.configure do |config|
  config.include RecipeAIHelpers
end
