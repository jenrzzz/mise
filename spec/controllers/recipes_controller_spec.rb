require 'rails_helper'

RSpec.describe RecipesController, type: :controller do
  render_views

  describe "GET #new" do
    it "shows the AI capture page when configured" do
      allow(RecipeAI).to receive(:configured?).and_return(true)

      get :new

      expect(response.body).to include("capture")
      expect(response.body).to include("Paste it, link it")
    end

    it "falls back to the manual form when the AI is not configured" do
      allow(RecipeAI).to receive(:configured?).and_return(false)

      get :new

      expect(response.body).to include("recipe[title]")
    end

    it "shows the manual form on request even when configured" do
      allow(RecipeAI).to receive(:configured?).and_return(true)

      get :new, params: { manual: 1 }

      expect(response.body).to include("recipe[title]")
    end
  end

  describe "POST #create" do
    it "re-renders the manual form (not AI capture) on validation failure" do
      allow(RecipeAI).to receive(:configured?).and_return(true)

      post :create, params: { recipe: { title: "", servings: 4 } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("recipe[title]")
    end
  end

  describe "POST #capture" do
    context "when the AI is configured" do
      before { allow(RecipeAI).to receive(:configured?).and_return(true) }

      it "creates a pending capture, enqueues the job, and redirects to the progress page" do
        expect {
          post :capture, params: { input: "mom's chili: brown a pound of beef..." }
        }.to change(RecipeCapture, :count).by(1)
          .and have_enqueued_job(RecipeCaptureJob)

        capture = RecipeCapture.last
        expect(capture).to be_pending
        expect(response).to redirect_to(recipe_capture_path(capture))
      end

      it "re-renders the capture page when the input is blank" do
        post :capture, params: { input: "   " }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(flash[:alert]).to match(/something to work with/i)
      end

      it "answers the share extension with the capture as JSON" do
        expect {
          post :capture, params: { input: "https://example.com/chili" }, format: :json
        }.to have_enqueued_job(RecipeCaptureJob)

        capture = RecipeCapture.last
        expect(response).to have_http_status(:accepted)
        expect(response.parsed_body).to include(
          "id" => capture.id,
          "status" => "pending",
          "url" => recipe_capture_url(capture)
        )
      end

      it "answers blank input with a JSON error" do
        post :capture, params: { input: "" }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body["error"]).to match(/something to work with/i)
      end
    end

    context "when the AI is not configured" do
      it "redirects to the manual form with an explanation" do
        allow(RecipeAI).to receive(:configured?).and_return(false)

        post :capture, params: { input: "some recipe" }

        expect(response).to redirect_to(new_recipe_path(manual: 1))
        expect(flash[:alert]).to match(/API key/i)
      end

      it "answers JSON with 503" do
        allow(RecipeAI).to receive(:configured?).and_return(false)

        post :capture, params: { input: "some recipe" }, format: :json

        expect(response).to have_http_status(:service_unavailable)
        expect(response.parsed_body["error"]).to match(/API key/i)
      end
    end
  end

  describe "POST #refine" do
    let!(:recipe) do
      household = Household.first_or_create!(name: "My Household")
      RecipeAI::Builder.new(household).create!(extracted_recipe_data)
    end

    it "applies the change and reports the summary" do
      stub_recipe_ai!(extracted_recipe_data(
        "servings" => 8,
        "change_summary" => "Doubled the recipe."
      ))

      post :refine, params: { id: recipe.id, instruction: "double it" }

      expect(response).to redirect_to(recipe)
      expect(flash[:notice]).to eq("Doubled the recipe.")
      expect(recipe.reload.servings).to eq(8)
    end

    it "redirects to manual editing when the AI is not configured" do
      allow(RecipeAI).to receive(:configured?).and_return(false)

      post :refine, params: { id: recipe.id, instruction: "double it" }

      expect(response).to redirect_to(edit_recipe_path(recipe))
    end

    it "surfaces AI failures without changing the recipe" do
      stub_recipe_ai!("not json")

      post :refine, params: { id: recipe.id, instruction: "double it" }

      expect(response).to redirect_to(recipe)
      expect(flash[:alert]).to be_present
      expect(recipe.reload.servings).to eq(4)
    end
  end
end
