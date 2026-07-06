require 'rails_helper'

RSpec.describe ShoppingItemsController, type: :controller do
  render_views

  let(:household) { Household.first_or_create!(name: "My Household") }
  let(:list) { create(:shopping_list, household: household) }

  describe "POST #create" do
    it "adds a free-text item at the end of the list" do
      list.shopping_items.create!(name: "existing", position: 5)

      post :create, params: { shopping_list_id: list.id, shopping_item: { name: "paper towels" } }

      item = list.shopping_items.find_by(name: "paper towels")
      expect(item.position).to eq(6)
    end

    it "rejects empty items" do
      post :create, params: { shopping_list_id: list.id, shopping_item: { name: "" } }

      expect(list.shopping_items.count).to eq(0)
      expect(flash[:alert]).to be_present
    end
  end

  describe "PATCH #update" do
    it "toggles checked state via turbo stream" do
      item = list.shopping_items.create!(name: "milk", position: 1)

      patch :update, params: { shopping_list_id: list.id, id: item.id }, format: :turbo_stream

      expect(item.reload).to be_checked
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include("shopping-progress")
    end
  end

  describe "DELETE #destroy" do
    it "removes the item" do
      item = list.shopping_items.create!(name: "milk", position: 1)

      expect {
        delete :destroy, params: { shopping_list_id: list.id, id: item.id }
      }.to change(list.shopping_items, :count).by(-1)
    end
  end
end
