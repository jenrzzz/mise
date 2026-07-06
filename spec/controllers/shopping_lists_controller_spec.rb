require 'rails_helper'

RSpec.describe ShoppingListsController, type: :controller do
  render_views

  let(:household) { Household.first_or_create!(name: "My Household") }
  let(:list) { create(:shopping_list, household: household) }

  describe "GET #index" do
    it "renders with and without lists" do
      get :index
      expect(response.body).to include("No shopping lists yet")

      list
      get :index
      expect(response.body).to include(list.display_name)
    end
  end

  describe "GET #show" do
    it "groups items by store section" do
      onion = create(:ingredient, name: "list onion", category: "produce")
      list.shopping_items.create!(ingredient: onion, quantity: 2, store_section: "produce", position: 1)
      list.shopping_items.create!(name: "paper towels", position: 2)

      get :show, params: { id: list.id }

      expect(response.body).to include("Produce")
      expect(response.body).to include("Other")
      expect(response.body).to include("paper towels")
    end
  end

  describe "PATCH #update" do
    it "completes and reopens the list" do
      patch :update, params: { id: list.id, status: "completed" }
      expect(list.reload).to be_completed

      patch :update, params: { id: list.id, status: "active" }
      expect(list.reload).to be_active
    end
  end
end
