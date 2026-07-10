require 'rails_helper'

RSpec.describe RecipeCapturesController, type: :controller do
  render_views

  let(:household) { Household.first_or_create!(name: "My Household") }

  describe "GET #show" do
    it "renders the progress page while pending" do
      capture = household.recipe_captures.create!(input: "some recipe")

      get :show, params: { id: capture.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Capturing your recipe")
    end

    it "redirects to the recipe once completed" do
      recipe = RecipeAI::Builder.new(household).create!(extracted_recipe_data)
      capture = household.recipe_captures.create!(input: "some recipe", status: "completed", recipe: recipe)

      get :show, params: { id: capture.id }

      expect(response).to redirect_to(recipe)
      expect(flash[:notice]).to match(/captured/i)
    end

    it "re-renders the capture form with the error and input when failed" do
      allow(RecipeAI).to receive(:configured?).and_return(true)
      capture = household.recipe_captures.create!(
        input: "my mystery text", status: "failed",
        error_message: "That didn't look like a recipe"
      )

      get :show, params: { id: capture.id }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("my mystery text")
      expect(flash[:alert]).to match(/look like a recipe/i)
    end
  end
end
