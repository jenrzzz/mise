require 'rails_helper'

# What each of mise's capabilities does for hob's agents (docs/HOB.md).
RSpec.describe Sentinel::Capabilities do
  let(:household) { create(:household) }
  let(:monday) { Date.current.beginning_of_week(:monday) }

  # run("mise.recipes", "q" => "chili"): the string keys are the arguments,
  # the symbol ones the delivery.
  def run(name, agent: "marley", **arguments)
    described_class.handler(name).new(household, arguments.stringify_keys, { "agent" => agent, "request" => "01J8Z4" }).call
  end

  it "registers each handler under the name its CAPABILITY declares" do
    described_class.handlers.each do |name, klass|
      expect(klass::CAPABILITY["name"]).to eq(name)
      expect(klass).to be < Sentinel::Capabilities::Base
    end
  end

  describe "recipes" do
    let!(:chili) { create(:recipe, household: household, title: "Weeknight Chili", prep_time_minutes: 10, cook_time_minutes: 20) }
    let!(:ragu) { create(:recipe, household: household, title: "Slow Lamb Ragu", prep_time_minutes: 30, cook_time_minutes: 180) }

    before do
      chili.tags << Tag.create!(name: "weeknight", category: "effort")
      beef = create(:ingredient, name: "ground beef", category: "protein")
      create(:recipe_ingredient, recipe: chili, ingredient: beef, position: 1)
      create(:recipe, household: create(:household), title: "Someone else's chili")
    end

    it "searches the household's collection by words, tag, ingredient, and time" do
      expect(run("mise.recipes")["recipes"].map { |r| r["title"] }).to contain_exactly("Weeknight Chili", "Slow Lamb Ragu")
      expect(run("mise.recipes", "q" => "chili")["recipes"].map { |r| r["title"] }).to eq([ "Weeknight Chili" ])
      expect(run("mise.recipes", "tag" => "Weeknight")["recipes"].map { |r| r["title"] }).to eq([ "Weeknight Chili" ])
      expect(run("mise.recipes", "ingredient" => "Ground Beef")["recipes"].map { |r| r["title"] }).to eq([ "Weeknight Chili" ])
      expect(run("mise.recipes", "max_minutes" => 60)["recipes"].map { |r| r["title"] }).to eq([ "Weeknight Chili" ])

      result = run("mise.recipes", "limit" => 1)
      expect(result.values_at("count", "total")).to eq([ 1, 2 ])
      expect(result["recipes"].first.keys).to include("id", "title", "total_minutes", "tags", "path")
      expect(result["notice"]).to eq(Sentinel::NOTICE)
    end

    it "gives one recipe in full, and a capture's progress" do
      full = run("mise.recipe.get", "id" => chili.id)["recipe"]
      expect(full["ingredients"].map { |i| i["name"] }).to eq([ "ground beef" ])
      expect(full["total_minutes"]).to eq(30)
      expect(full["path"]).to eq("/recipes/#{chili.id}")

      capture = household.recipe_captures.create!(input: "a url", status: :completed, recipe: chili)
      seen = run("mise.recipe.get", "capture" => capture.id)
      expect(seen["capture"]).to eq("id" => capture.id, "status" => "completed", "error" => nil)
      expect(seen["recipe"]["title"]).to eq("Weeknight Chili")

      expect { run("mise.recipe.get", "id" => ragu.id + 100) }.to raise_error(Sentinel::NotFound)
      expect { run("mise.recipe.get") }.to raise_error(Sentinel::Error, /id or capture/)
      expect { run("mise.recipe.get", "id" => "abc") }.to raise_error(Sentinel::Error, /whole number/)
    end

    it "saves a structured recipe at once, noting who added it" do
      result = run("mise.recipe.add", "recipe" => extracted_recipe_data.except("change_summary"))

      recipe = household.recipes.find(result["recipe"]["id"])
      expect(recipe.title).to eq("Weeknight Chili")
      expect(recipe.recipe_ingredients.count).to eq(3)
      expect(recipe.source_notes).to eq("added by marley")
      expect(result["recipe"]["steps"].size).to eq(2)
    end

    it "takes a bare recipe: a title, ingredient names, and step instructions" do
      result = run("mise.recipe.add", "recipe" => {
        "title" => "Toast", "ingredients" => [ { "name" => "bread" } ], "steps" => [ { "instruction" => "Toast it." } ]
      })

      recipe = household.recipes.find(result["recipe"]["id"])
      expect(recipe.servings).to eq(4)
      expect(recipe.recipe_ingredients.first.preparation).to eq("as needed")
    end

    it "queues a capture for a URL or pasted text, and refuses one when extraction is not configured" do
      allow(RecipeAI).to receive(:configured?).and_return(true)

      result = nil
      expect { result = run("mise.recipe.add", "input" => "https://example.com/chili") }
        .to have_enqueued_job(RecipeCaptureJob)
      expect(result["capture"]["status"]).to eq("pending")
      expect(household.recipe_captures.last.input).to eq("https://example.com/chili")

      allow(RecipeAI).to receive(:configured?).and_return(false)
      expect { run("mise.recipe.add", "input" => "text") }.to raise_error(Sentinel::Unavailable)
      expect { run("mise.recipe.add") }.to raise_error(Sentinel::Error, /recipe or input/)
      expect { run("mise.recipe.add", "recipe" => { "title" => "x" }, "input" => "y") }.to raise_error(Sentinel::Error, /not both/)
    end
  end

  describe "the plan" do
    let(:recipe) { create(:recipe, household: household, title: "Tuesday Tacos", servings: 4) }

    it "shows every day of a week, planned or not, and the list built from it" do
      plan = create(:meal_plan, household: household)
      create(:planned_meal, meal_plan: plan, recipe: recipe, date: monday + 1, meal_type: "dinner")
      create(:planned_meal, :leftovers, meal_plan: plan, date: monday + 2, meal_type: "dinner")
      create(:shopping_list, household: household, meal_plan: plan, status: "active")

      result = run("mise.plan")["plan"]

      expect(result["id"]).to eq(plan.id)
      expect(result["days"].size).to eq(7)
      expect(result["days"].map { |d| d["meals"].size }).to eq([ 0, 1, 1, 0, 0, 0, 0 ])
      tuesday = result["days"][1]["meals"].first
      expect(tuesday.values_at("meal_type", "servings")).to eq([ "dinner", 4 ])
      expect(tuesday["recipe"]).to eq("id" => recipe.id, "title" => "Tuesday Tacos")
      expect(result["days"][2]["meals"].first).to include("recipe" => nil, "note" => "Leftovers from earlier this week")
      expect(result["shopping_list"]).to include("status" => "active", "items" => 0)

      empty = run("mise.plan", "week" => "next")["plan"]
      expect(empty["id"]).to be_nil
      expect(empty["week_starting"]).to eq((monday + 7).to_s)
      expect(run("mise.plan", "week" => (monday + 10).to_s)["plan"]["week_starting"]).to eq((monday + 7).to_s)
      expect { run("mise.plan", "week" => "someday") }.to raise_error(Sentinel::Error, /must be a date/)
    end

    it "adds a recipe on the first open day, or a note on a named day, and takes a meal off again" do
      added = run("mise.plan.add", "recipe_id" => recipe.id)
      expect(added["meal"]["recipe"]["title"]).to eq("Tuesday Tacos")
      expect(added["meal"]["meal_type"]).to eq("dinner")
      expect(Date.parse(added["meal"]["date"])).to be_between(Date.current, monday + 6).inclusive
      expect(added["plan"]["week_starting"]).to eq(monday.to_s)

      noted = run("mise.plan.add", "note" => "eating out", "date" => (monday + 7).to_s, "meal_type" => "lunch")
      expect(noted["meal"]).to include("recipe" => nil, "note" => "eating out", "meal_type" => "lunch")
      expect(household.meal_plans.for_week(monday + 7)).to exist

      removed = run("mise.plan.remove", "meal_id" => noted["meal"]["id"])
      expect(removed["removed"]["id"]).to eq(noted["meal"]["id"])
      expect(PlannedMeal.exists?(noted["meal"]["id"])).to be(false)
      expect(household.recipes).to include(recipe)

      expect { run("mise.plan.add", "recipe_id" => recipe.id + 100) }.to raise_error(Sentinel::NotFound)
      expect { run("mise.plan.add", "note" => "x", "meal_type" => "brunch") }.to raise_error(Sentinel::Error, /meal_type/)
      expect { run("mise.plan.remove", "meal_id" => 999) }.to raise_error(Sentinel::NotFound)
    end

    it "cannot remove another household's meal" do
      other = create(:planned_meal, meal_plan: create(:meal_plan, household: create(:household)))

      expect { run("mise.plan.remove", "meal_id" => other.id) }.to raise_error(Sentinel::NotFound)
      expect(PlannedMeal.exists?(other.id)).to be(true)
    end
  end

  describe "the shopping list" do
    it "shows the current list in store order, or none" do
      expect(run("mise.shopping_list")["list"]).to be_nil

      list = create(:shopping_list, :active, household: household, name: "Saturday")
      create(:shopping_item, shopping_list: list, ingredient: create(:ingredient, name: "milk", category: "dairy"),
                             store_section: "dairy", quantity: 1, unit: "gal", position: 2)
      create(:shopping_item, shopping_list: list, ingredient: nil, name: "paper towels", store_section: "household",
                             position: 1, checked: true)

      result = run("mise.shopping_list")
      expect(result["list"]).to include("id" => list.id, "name" => "Saturday", "count" => 2, "unchecked" => 1)
      expect(result["list"]["items"].map { |i| i["name"] }).to eq([ "paper towels", "milk" ])
      expect(result["list"]["items"].last).to include("quantity" => 1, "unit" => "gal", "section" => "dairy", "checked" => false)
      expect(result["lists"].map { |l| l["id"] }).to eq([ list.id ])

      expect { run("mise.shopping_list", "id" => list.id + 100) }.to raise_error(Sentinel::NotFound)
    end

    it "adds items to the current list, matching ingredients it knows, or starts one" do
      create(:ingredient, name: "Yellow Onion", category: "produce")

      result = run("mise.shopping_list.add", "items" => [
        { "name" => "yellow onion", "quantity" => 2 },
        { "name" => "paper towels", "section" => "household", "notes" => "the big pack" }
      ])

      list = household.shopping_lists.find(result["list"]["id"])
      expect(list.status).to eq("active")
      expect(result["added"].map { |i| i["name"] }).to eq([ "Yellow Onion", "paper towels" ]), "an item matched to an ingredient shows its name"
      expect(result["added"].first).to include("section" => "produce", "quantity" => 2)
      expect(list.shopping_items.first.ingredient.name).to eq("Yellow Onion")
      expect(list.shopping_items.last.notes).to eq("the big pack; added by marley")
      expect(list.shopping_items.map(&:position)).to eq([ 1, 2 ])

      again = run("mise.shopping_list.add", "items" => [ { "name" => "eggs" } ])
      expect(again["list"]["id"]).to eq(list.id), "the current list, not another"
      expect(list.shopping_items.reload.last.position).to eq(3)

      expect { run("mise.shopping_list.add", "items" => []) }.to raise_error(Sentinel::Error, /non-empty/)
      expect { run("mise.shopping_list.add", "items" => [ { "name" => "x", "section" => "aisle 9" } ]) }
        .to raise_error(Sentinel::Error, /section must be one of/)
      expect(list.shopping_items.count).to eq(3), "nothing half-added"
    end

    it "checks an item off and back on" do
      list = create(:shopping_list, :active, household: household)
      item = create(:shopping_item, shopping_list: list, ingredient: nil, name: "milk", position: 1)

      checked = run("mise.shopping_list.check", "item_id" => item.id)
      expect(checked["item"]["checked"]).to be(true)
      expect(checked["list"]).to eq("id" => list.id, "unchecked" => 0)
      expect(run("mise.shopping_list.check", "item_id" => item.id, "checked" => false)["item"]["checked"]).to be(false)

      other = create(:shopping_item, shopping_list: create(:shopping_list, household: create(:household)), ingredient: nil, name: "x")
      expect { run("mise.shopping_list.check", "item_id" => other.id) }.to raise_error(Sentinel::NotFound)
    end

    it "generates the week's list from the plan, and refuses an empty week" do
      plan = create(:meal_plan, household: household)
      recipe = create(:recipe, household: household, servings: 2)
      create(:recipe_ingredient, recipe: recipe, ingredient: create(:ingredient, name: "chicken thigh", category: "protein"),
                                 quantity: 1, unit: "lb", position: 1)
      create(:planned_meal, meal_plan: plan, recipe: recipe, date: monday, meal_type: "dinner", servings: 4)

      result = run("mise.shopping_list.generate")

      expect(result["list"]["items"].first).to include("name" => "chicken thigh", "quantity" => 2, "unit" => "lb", "section" => "meat")
      expect(result["list"]["meal_plan"]["id"]).to eq(plan.id)

      expect { run("mise.shopping_list.generate", "week" => "next") }.to raise_error(Sentinel::Error, /nothing is planned/)
    end
  end

  describe "the chefs" do
    it "opens a consultation, answers in one piece with no tools, and can be continued" do
      fake = stub_ai_gateway!("[saffron]\nBraise them.\n[maggie]\nOr soup.")

      result = run("mise.chefs.ask", "message" => "What do we do with leeks?")

      expect(result["replies"]).to eq([ { "speaker" => "saffron", "content" => "Braise them." },
                                        { "speaker" => "maggie", "content" => "Or soup." } ])
      expect(result["actions"]).to eq([])
      expect(fake.tools).to be_empty
      expect(fake.instructions).to include("This conversation is with marley")
      session = household.chat_sessions.find(result["session"])
      expect(session.source).to eq("hob:marley")
      expect(session.title).to eq("What do we do with leeks?")
      expect(ChatSession.for_context(household, nil)).not_to eq(session)

      continued = stub_ai_gateway!("[maggie]\nSoup, I said.")
      run("mise.chefs.ask", "message" => "Which?", "session" => session.id)
      expect(continued.messages.map(&:content)).to include("What do we do with leeks?", "[saffron]\nBraise them.")

      expect { run("mise.chefs.ask", "message" => "hi", "session" => session.id, agent: "skipsy") }
        .to raise_error(Sentinel::Error, /belongs to marley/)
      expect { run("mise.chefs.ask", "message" => "hi", "session" => session.id + 100) }.to raise_error(Sentinel::NotFound)
    end

    it "gives them their tools only when told they may act, and reports what they did" do
      fake = stub_ai_gateway!("[maggie]\nDone.")

      run("mise.chefs.ask", "message" => "Plan tacos", "act" => true)

      expect(fake.tools.map(&:name)).to include("add_to_meal_plan", "add_to_shopping_list", "save_recipe")

      session = household.chat_sessions.consultations.last
      allow(Companions::Responder).to receive(:new).and_wrap_original do |original, *args, **kwargs|
        original.call(*args, **kwargs).tap do
          session.chat_messages.create!(role: "event", content: "📅 Tacos planned for Tuesday dinner")
        end
      end
      result = run("mise.chefs.ask", "message" => "Go on then", "act" => true, "session" => session.id)
      expect(result["actions"]).to eq([ "📅 Tacos planned for Tuesday dinner" ])
    end

    it "talks about a recipe or a week when pointed at one" do
      recipe = create(:recipe, household: household, title: "Weeknight Chili")
      fake = stub_ai_gateway!("[saffron]\nMore cumin.")

      result = run("mise.chefs.ask", "message" => "Thoughts?", "recipe_id" => recipe.id)

      expect(fake.instructions).to include("looking at this recipe").and include("Weeknight Chili")
      expect(household.chat_sessions.find(result["session"]).context).to eq(recipe)

      stub_ai_gateway!("[maggie]\nToo much pasta.")
      result = run("mise.chefs.ask", "message" => "How's the week?", "week" => "next")
      expect(household.chat_sessions.find(result["session"]).context.week_starting).to eq(monday + 7)

      expect { run("mise.chefs.ask", "message" => "?", "act" => "yes") }.to raise_error(Sentinel::Error, /act must be/)
      expect { run("mise.chefs.ask", "message" => "  ") }.to raise_error(Sentinel::Error, /message is required/)
    end

    it "is unavailable, not broken, when the companions cannot answer" do
      allow(AIGateway).to receive(:configured?).and_return(false)
      expect { run("mise.chefs.ask", "message" => "hi") }.to raise_error(Sentinel::Unavailable, /API key/)

      fake = stub_ai_gateway!("x")
      allow(fake).to receive(:ask).and_raise(RubyLLM::Error.new(nil, "overloaded"))
      expect { run("mise.chefs.ask", "message" => "hi") }.to raise_error(Sentinel::Unavailable, /overloaded/)
    end
  end

  describe "preferences" do
    it "records what a member said, once, and updates it when said again" do
      first = run("mise.preference.record", "member" => "Tessa", "kind" => "craving", "subject" => "pickles",
                                            "until" => (Date.current + 14).to_s)
      expect(first["preference"]).to include("member" => "tessa", "kind" => "craving", "subject" => "pickles",
                                             "until" => (Date.current + 14).to_s, "source" => "hob:marley", "ended_at" => nil)

      again = run("mise.preference.record", "member" => "tessa", "kind" => "craving", "subject" => "Pickles", "note" => "the sour kind")
      expect(again["preference"]["id"]).to eq(first["preference"]["id"])
      expect(again["preference"]["note"]).to eq("the sour kind")
      expect(again["preference"]["until"]).to eq((Date.current + 14).to_s), "left alone when not given"
      expect(household.preferences.count).to eq(1)

      expect { run("mise.preference.record", "member" => "Tessa Smith", "kind" => "like", "subject" => "x") }
        .to raise_error(ActiveRecord::RecordInvalid, /lowercase name/)
      expect { run("mise.preference.record", "member" => "tessa", "kind" => "whim", "subject" => "x") }
        .to raise_error(Sentinel::Error, /kind must be one of/)
      expect { run("mise.preference.record", "member" => "tessa", "kind" => "craving", "subject" => "x", "until" => "2020-01-01") }
        .to raise_error(Sentinel::Error, /in the past/)
    end

    it "lists the active ones by member and kind, the ended ones on request, and ends one" do
      create(:preference, :allergy, household: household, member: "tessa")
      craving = create(:preference, :craving, household: household, member: "tessa")
      create(:preference, household: household, member: "jenner", kind: "dislike", subject: "raw tomato")
      create(:preference, :ended, household: household, member: "jenner", subject: "beets")
      create(:preference, household: create(:household), member: "stranger")

      all = run("mise.preferences")
      expect(all["preferences"].map { |p| [ p["member"], p["kind"], p["subject"] ] })
        .to eq([ [ "jenner", "dislike", "raw tomato" ], [ "tessa", "allergy", "shellfish" ], [ "tessa", "craving", "pickles" ] ])
      expect(all["members"]).to eq(%w[jenner tessa])
      expect(run("mise.preferences", "member" => "tessa", "kind" => "allergy")["preferences"].size).to eq(1)
      expect(run("mise.preferences", "ended" => true)["preferences"].size).to eq(4)

      ended = run("mise.preference.drop", "id" => craving.id)
      expect(ended["preference"]["ended_at"]).to be_present
      expect(craving.reload.ended_by).to eq("hob:marley")
      expect(run("mise.preferences")["preferences"].size).to eq(2)
      expect(run("mise.preference.drop", "id" => craving.id)["preference"]["ended_at"]).to eq(ended["preference"]["ended_at"])
      expect { run("mise.preference.drop", "id" => 999) }.to raise_error(Sentinel::NotFound)
    end
  end
end
