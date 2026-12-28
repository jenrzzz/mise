require "rails_helper"

# The JSON API the iOS app speaks (Api::V1, docs/API.md).
RSpec.describe "API", type: :request do
  include ActiveJob::TestHelper

  let(:headers) { api_headers }

  def json = response.parsed_body

  it "wants a key" do
    get api_v1_recipes_path
    expect(response).to have_http_status(:unauthorized)
    get api_v1_recipes_path, headers: { "Authorization" => "Bearer mise_nope" }
    expect(response).to have_http_status(:unauthorized)
    expect(json).to eq("error" => "sign in first")
  end

  it "answers 404 as JSON" do
    get api_v1_recipe_path(0), headers: headers
    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => "not found")
  end

  describe "recipes" do
    let!(:chili) { create(:recipe, household: household, title: "Weeknight Chili", total_time_minutes: 25) }
    let!(:roast) { create(:recipe, household: household, title: "Sunday Roast", total_time_minutes: 180) }

    it "lists, searches and filters" do
      get api_v1_recipes_path, headers: headers
      expect(json["recipes"].map { |r| r["title"] }).to contain_exactly("Weeknight Chili", "Sunday Roast")
      expect(json).to include("total" => 2, "next_page" => nil)

      get api_v1_recipes_path(q: "chili"), headers: headers
      expect(json["recipes"].map { |r| r["id"] }).to eq([ chili.id ])

      get api_v1_recipes_path(quick: 1), headers: headers
      expect(json["recipes"].map { |r| r["id"] }).to eq([ chili.id ])
    end

    it "shows one, with ingredients and steps" do
      get api_v1_recipe_path(chili), headers: headers
      expect(json).to include("title" => "Weeknight Chili", "ingredients" => be_an(Array), "steps" => be_an(Array))
    end

    it "deletes one" do
      delete api_v1_recipe_path(chili), headers: headers
      expect(response).to have_http_status(:no_content)
      expect(Recipe.exists?(chili.id)).to be(false)
    end

    it "plans one for the next open dinner" do
      post plan_api_v1_recipe_path(chili), headers: headers
      expect(response).to have_http_status(:created)
      expect(json["day"]).to eq("today")
      expect(json["plan"]["days"].flat_map { |d| d["meals"] }.map { |m| m.dig("recipe", "id") }).to eq([ chili.id ])
    end

    it "puts several together to cook at once, in the order asked" do
      theirs = create(:recipe, household: create(:household, name: "Next Door"))
      get api_v1_cook_path(recipes: "#{chili.id},#{roast.id},#{theirs.id}"), headers: headers
      expect(json["longest_minutes"]).to eq(180)
      expect(json["dishes"].map { |d| [ d["recipe"]["title"], d["minutes"], d["start_after_minutes"] ] })
        .to eq([ [ "Weeknight Chili", 25, 155 ], [ "Sunday Roast", 180, 0 ] ])
      expect(json["dishes"].first["recipe"]).to include("ingredients" => be_an(Array), "steps" => be_an(Array))

      get api_v1_cook_path, headers: headers
      expect(json).to eq("dishes" => [], "longest_minutes" => 0)
    end

    it "hands a capture to the chefs and reports on it" do
      allow(AIGateway).to receive(:configured?).and_return(true)
      post capture_api_v1_recipes_path, params: { input: "https://example.com/chili" }, headers: headers, as: :json
      expect(response).to have_http_status(:accepted)
      expect(json).to include("status" => "pending", "recipe" => nil)

      get api_v1_recipe_captures_path, headers: headers
      expect(json["captures"].map { |c| c["id"] }).to eq([ RecipeCapture.last.id ])

      allow(RecipeAI::Extractor).to receive(:new).and_return(double(extract: extracted_recipe_data))
      perform_enqueued_jobs
      get api_v1_recipe_capture_path(RecipeCapture.last), headers: headers
      expect(json).to include("status" => "completed", "recipe" => include("title" => "Weeknight Chili"))

      get api_v1_recipe_captures_path, headers: headers
      expect(json["captures"]).to be_empty
    end

    it "says so when there is nothing to capture, or no AI to do it" do
      post capture_api_v1_recipes_path, params: { input: " " }, headers: headers, as: :json
      expect(response).to have_http_status(:service_unavailable)

      allow(AIGateway).to receive(:configured?).and_return(true)
      post capture_api_v1_recipes_path, params: { input: " " }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refines one" do
      allow(AIGateway).to receive(:configured?).and_return(true)
      allow(RecipeAI::Refiner).to receive(:new).and_return(double(refine!: "Doubled it."))
      post refine_api_v1_recipe_path(chili), params: { instruction: "double it" }, headers: headers, as: :json
      expect(json).to include("summary" => "Doubled it.", "recipe" => include("id" => chili.id))
    end
  end

  describe "the plan" do
    let(:monday) { Date.current.beginning_of_week(:monday) }
    let!(:recipe) { create(:recipe, household: household) }

    it "shows a week, every day of it" do
      get "/api/v1/plan", headers: headers
      expect(json).to include("week_starting" => monday.to_s, "shopping_list" => nil)
      expect(json["days"].size).to eq(7)

      get "/api/v1/plan/#{monday + 9}", headers: headers
      expect(json["week_starting"]).to eq((monday + 7).to_s)

      get "/api/v1/plan/soon", headers: headers
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "plans a meal, removes it, and builds the list" do
      get "/api/v1/plan", headers: headers
      plan = json["id"]

      post api_v1_meal_plan_shopping_list_path(plan), headers: headers
      expect(response).to have_http_status(:unprocessable_content)

      post api_v1_meal_plan_planned_meals_path(plan), headers: headers, as: :json,
           params: { recipe_id: recipe.id, date: monday.to_s, meal_type: "dinner" }
      expect(response).to have_http_status(:created)
      meal = json["days"].first["meals"].first
      expect(meal).to include("meal_type" => "dinner", "recipe" => include("id" => recipe.id))

      post api_v1_meal_plan_planned_meals_path(plan), headers: headers, as: :json,
           params: { recipe_id: recipe.id, date: (monday + 20).to_s, meal_type: "dinner" }
      expect(response).to have_http_status(:unprocessable_content)

      post api_v1_meal_plan_shopping_list_path(plan), headers: headers
      expect(response).to have_http_status(:created)
      expect(json).to include("status" => "active", "sections" => ShoppingItem::STORE_SECTIONS)

      delete api_v1_meal_plan_planned_meal_path(plan, meal["id"]), headers: headers
      expect(json["days"].first["meals"]).to be_empty
    end
  end

  describe "shopping" do
    let!(:list) { create(:shopping_list, household: household, status: "active") }
    let!(:milk) { list.shopping_items.create!(name: "milk", position: 1, store_section: "dairy") }

    it "lists the lists" do
      get api_v1_shopping_lists_path, headers: headers
      expect(json["in_progress"]).to contain_exactly(include("id" => list.id, "count" => 1, "unchecked" => 1))
      expect(json["completed"]).to be_empty
    end

    it "checks an item the way it is told, however often" do
      2.times do
        patch api_v1_shopping_list_item_path(list, milk), params: { checked: true }, headers: headers, as: :json
        expect(json).to include("unchecked" => 0)
      end
      expect(milk.reload).to be_checked

      patch api_v1_shopping_list_item_path(list, milk), params: { checked: "maybe" }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "adds and removes an item, and finishes the list" do
      post api_v1_shopping_list_items_path(list), params: { name: "paper towels", section: "household" }, headers: headers, as: :json
      expect(response).to have_http_status(:created)
      expect(json["items"].last).to include("name" => "paper towels", "section" => "household")

      post api_v1_shopping_list_items_path(list), params: { name: "" }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)

      delete api_v1_shopping_list_item_path(list, milk), headers: headers
      expect(json["items"].map { |i| i["name"] }).to eq([ "paper towels" ])

      patch api_v1_shopping_list_path(list), params: { status: "completed" }, headers: headers, as: :json
      expect(json["status"]).to eq("completed")
    end
  end

  describe "the chat" do
    it "opens the kitchen conversation, takes a message, and shows the reply" do
      get api_v1_chat_path, headers: headers
      expect(json).to include("title" => "Kitchen chat", "replying" => false, "messages" => [])
      expect(json["prompts"]).to include("What should I make tonight?")

      post api_v1_chat_messages_path, params: { content: "dinner?" }, headers: headers, as: :json
      expect(response).to have_http_status(:service_unavailable)

      stub_ai_gateway!("[maggie]\nSoup.")
      post api_v1_chat_messages_path, params: { content: "dinner?" }, headers: headers, as: :json
      expect(response).to have_http_status(:created)
      expect(json["replying"]).to be(true)

      perform_enqueued_jobs
      get api_v1_chat_path, headers: headers
      expect(json["replying"]).to be(false)
      expect(json["messages"].last).to include("role" => "assistant", "speaker" => "Maggie", "content" => "Soup.")
    end

    it "keeps a conversation per recipe" do
      recipe = create(:recipe, household: household, title: "Chili")
      get api_v1_chat_path(context_type: "recipe", context_id: recipe.id), headers: headers
      expect(json).to include("title" => "About Chili", "context_type" => "recipe", "context_id" => recipe.id)
    end
  end
end
