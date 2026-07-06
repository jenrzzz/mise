require 'rails_helper'

RSpec.describe IngredientsController, type: :controller do
  render_views

  describe "POST #create" do
    let(:valid_attributes) do
      { name: "New Ingredient", category: "produce" }
    end

    let(:invalid_attributes) do
      { name: "", category: "produce" }
    end

    context "with valid parameters" do
      it "creates a new Ingredient" do
        expect {
          post :create, params: { ingredient: valid_attributes }
        }.to change(Ingredient, :count).by(1)
      end

      it "redirects to ingredients index for HTML requests" do
        post :create, params: { ingredient: valid_attributes }
        expect(response).to redirect_to(ingredients_path)
      end

      context "with turbo stream format" do
        it "responds with turbo stream" do
          post :create, params: { ingredient: valid_attributes }, format: :turbo_stream
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        end

        it "includes the new ingredient data" do
          post :create, params: { ingredient: valid_attributes }, format: :turbo_stream
          expect(response.body).to include("New Ingredient")
        end
      end
    end

    context "with invalid parameters" do
      it "does not create a new Ingredient" do
        expect {
          post :create, params: { ingredient: invalid_attributes }
        }.not_to change(Ingredient, :count)
      end

      it "renders unprocessable entity for HTML requests" do
        post :create, params: { ingredient: invalid_attributes }
        expect(response).to have_http_status(:unprocessable_entity)
      end

      context "with turbo stream format" do
        it "responds with turbo stream error" do
          post :create, params: { ingredient: invalid_attributes }, format: :turbo_stream
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end
  end
end
