require 'rails_helper'

RSpec.describe RecipeAI::Extractor do
  let(:extractor) { described_class.new }

  it "raises NotConfiguredError without an API key" do
    allow(RecipeAI).to receive(:configured?).and_return(false)

    expect { extractor.extract("some recipe") }.to raise_error(RecipeAI::NotConfiguredError)
  end

  it "raises on blank input" do
    allow(RecipeAI).to receive(:configured?).and_return(true)

    expect { extractor.extract("   ") }.to raise_error(RecipeAI::ExtractionError, /something to work with/i)
  end

  it "returns structured data for pasted text" do
    stub_recipe_ai!(extracted_recipe_data)

    data = extractor.extract("mom's chili: brown a pound of beef...")

    expect(data["title"]).to eq("Weeknight Chili")
    expect(data["source_url"]).to be_nil
  end

  it "sends the user's text to the model" do
    fake = stub_recipe_ai!(extracted_recipe_data)

    extractor.extract("secret family recipe text")

    expect(fake.asked).to include("secret family recipe text")
  end

  it "parses JSON out of a prose-wrapped string response" do
    stub_recipe_ai!("Here you go:\n```json\n#{extracted_recipe_data.to_json}\n```")

    data = extractor.extract("some recipe")

    expect(data["title"]).to eq("Weeknight Chili")
  end

  it "raises ExtractionError when the response has no JSON" do
    stub_recipe_ai!("I'm sorry, I can't help with that.")

    expect { extractor.extract("some recipe") }.to raise_error(RecipeAI::ExtractionError)
  end

  it "raises ExtractionError when the input wasn't a recipe (null title)" do
    stub_recipe_ai!(extracted_recipe_data("title" => nil))

    expect { extractor.extract("asdf jkl") }.to raise_error(RecipeAI::ExtractionError, /didn't look like a recipe/i)
  end

  it "fetches URL-only input and records the source" do
    stub_recipe_ai!(extracted_recipe_data)
    allow(RecipeAI::UrlFetcher).to receive(:fetch)
      .with("https://example.com/chili").and_return("Chili page text")

    data = extractor.extract("https://example.com/chili")

    expect(data["source_url"]).to eq("https://example.com/chili")
    expect(RecipeAI::UrlFetcher).to have_received(:fetch)
  end

  it "does not treat text containing a URL as URL-only input" do
    stub_recipe_ai!(extracted_recipe_data)
    allow(RecipeAI::UrlFetcher).to receive(:fetch)

    extractor.extract("I found this at https://example.com/chili — beef, onion, tomatoes")

    expect(RecipeAI::UrlFetcher).not_to have_received(:fetch)
  end
end
