require 'rails_helper'

RSpec.describe ChatSessionsController, type: :controller do
  render_views

  let(:household) { Household.first_or_create!(name: "My Household") }

  describe "GET #show" do
    it "opens the freeform chat" do
      get :show

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Kitchen chat")
      expect(response.body).to include("Chef Saffron")
    end

    it "opens a recipe-context chat" do
      recipe = create(:recipe, household: household, title: "Chili")

      get :show, params: { context_type: "recipe", context_id: recipe.id }

      expect(response.body).to include("About Chili")
    end

    it "falls back to freeform for a bogus context" do
      get :show, params: { context_type: "recipe", context_id: 999_999 }

      expect(response.body).to include("Kitchen chat")
    end
  end
end
