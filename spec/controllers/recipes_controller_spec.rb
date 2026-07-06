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
    context "when extraction succeeds" do
      before { stub_recipe_ai!(extracted_recipe_data) }

      it "creates the recipe and redirects to it" do
        expect {
          post :capture, params: { input: "mom's chili: brown a pound of beef..." }
        }.to change(Recipe, :count).by(1)

        expect(response).to redirect_to(Recipe.last)
        expect(flash[:notice]).to match(/captured/i)
      end
    end

    context "when the AI is not configured" do
      it "redirects to the manual form with an explanation" do
        allow(RecipeAI).to receive(:configured?).and_return(false)

        post :capture, params: { input: "some recipe" }

        expect(response).to redirect_to(new_recipe_path(manual: 1))
        expect(flash[:alert]).to match(/API key/i)
      end
    end

    context "when extraction fails" do
      it "re-renders the capture page preserving the input" do
        stub_recipe_ai!("no json here")

        post :capture, params: { input: "my mystery text" }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include("my mystery text")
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
