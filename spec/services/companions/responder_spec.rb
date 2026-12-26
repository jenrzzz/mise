require 'rails_helper'

RSpec.describe Companions::Responder do
  let(:household) { create(:household) }
  let(:session) { create(:chat_session, household: household) }
  let(:responder) { described_class.new(session) }

  def ask!(content)
    session.chat_messages.create!(role: "user", content: content)
  end

  it "raises NotConfiguredError without an API key" do
    allow(AIGateway).to receive(:configured?).and_return(false)
    ask!("hello")

    expect { responder.respond! }.to raise_error(RecipeAI::NotConfiguredError)
  end

  it "splits speaker-tagged segments into attributed messages" do
    stub_ai_gateway!("[saffron]\nSear it hard, don't crowd the pan.\n[maggie]\nOr just use the slow cooker.")
    ask!("How should I cook this?")

    messages = responder.respond!

    expect(messages.map(&:speaker)).to eq(%w[saffron maggie])
    expect(messages.first.content).to include("Sear it hard")
    expect(messages.last.role).to eq("assistant")
  end

  it "keeps untagged replies as a single unattributed message" do
    stub_ai_gateway!("Just cook it, dear.")
    ask!("ok")

    messages = responder.respond!

    expect(messages.size).to eq(1)
    expect(messages.first.speaker).to be_nil
  end

  it "replays prior conversation into the model, tagged by speaker" do
    fake = stub_ai_gateway!("[maggie]\nTold you so.")
    session.chat_messages.create!(role: "user", content: "earlier question")
    session.chat_messages.create!(role: "assistant", speaker: "saffron", content: "earlier answer")
    ask!("follow-up")

    responder.respond!

    replayed = fake.messages.map(&:content)
    expect(replayed).to include("earlier question")
    expect(replayed).to include("[saffron]\nearlier answer")
    expect(fake.asked).to eq("follow-up")
  end

  it "registers the household tools" do
    fake = stub_ai_gateway!("[saffron]\nok")
    ask!("hi")

    responder.respond!

    expect(fake.tools.map(&:name)).to contain_exactly(
      "search_recipes", "add_to_meal_plan", "add_to_shopping_list", "save_recipe"
    )
  end

  it "records a usage event against the session" do
    stub_ai_gateway!("[saffron]\nok")
    ask!("hi")

    expect { responder.respond! }.to change(AIUsageEvent, :count).by(1)

    event = AIUsageEvent.last
    expect(event.role).to eq("companion")
    expect(event.ref).to eq("chat_session/#{session.id}")
  end

  it "injects the surface context into the instructions" do
    recipe = create(:recipe, household: household, title: "Weeknight Chili")
    recipe_session = ChatSession.for_context(household, recipe)
    fake = stub_ai_gateway!("[saffron]\nok")
    recipe_session.chat_messages.create!(role: "user", content: "hi")

    described_class.new(recipe_session).respond!

    expect(fake.instructions).to include("Weeknight Chili")
    expect(fake.instructions).to include("Chef Saffron")
  end

  it "answers in one piece with no tools when consulted through hob" do
    fake = stub_ai_gateway!("[maggie]\nSoup. Always soup.")
    consult = ChatSession.open_consultation(household, agent: "marley")
    consult.chat_messages.create!(role: "user", content: "What can we do with leeks?")
    expect(Turbo::StreamsChannel).not_to receive(:broadcast_append_to)
    expect(Turbo::StreamsChannel).not_to receive(:broadcast_remove_to)

    messages = described_class.new(consult, tools: false, broadcast: false).respond!

    expect(messages.map(&:content)).to eq([ "Soup. Always soup." ])
    expect(fake.tools).to be_empty
    expect(fake.instructions).to include("no tools in this conversation")
    expect(fake.instructions).to include("This conversation is with marley")
  end

  it "tells the companions what the household has said about food" do
    create(:preference, :allergy, household: household, member: "tessa")
    create(:preference, :craving, household: household, member: "tessa", until_on: Date.current + 7)
    create(:preference, household: household, member: "jenner", kind: "dislike", subject: "raw tomato")
    create(:preference, :ended, household: household, member: "jenner", subject: "beets")
    fake = stub_ai_gateway!("[saffron]\nNoted.")
    ask!("dinner?")

    responder.respond!

    expect(fake.instructions).to include("- tessa: allergy: shellfish; craving: pickles (until #{(Date.current + 7).strftime('%b %-d')})")
    expect(fake.instructions).to include("- jenner: dislike: raw tomato")
    expect(fake.instructions).not_to include("beets")
    expect(fake.instructions).not_to include("Who is asking")
  end
end
