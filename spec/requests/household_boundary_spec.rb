require "rails_helper"

# Another household's recipes are not there, whatever id is asked for.
RSpec.describe "Another household's recipe", type: :request do
  let(:theirs) { create(:recipe, household: create(:household, name: "Next Door"), title: "Secret Sauce") }

  before do
    cook # and their household, before there is a second one
    sign_in
    expect(theirs.household).not_to eq(household)
  end

  it "can't be opened, edited, refined or deleted" do
    [
      -> { get "/recipes/#{theirs.id}" },
      -> { get "/recipes/#{theirs.id}/edit" },
      -> { patch "/recipes/#{theirs.id}", params: { recipe: { title: "Mine now" } } },
      -> { post "/recipes/#{theirs.id}/refine", params: { instruction: "double it" } },
      -> { delete "/recipes/#{theirs.id}" }
    ].each do |ask|
      ask.call
      expect(response).to have_http_status(:not_found)
    end
    expect(theirs.reload.title).to eq("Secret Sauce")
  end

  it "can't be planned" do
    plan = create(:meal_plan, household: household)
    post "/meal_plans/#{plan.id}/planned_meals", params: { planned_meal: { recipe_id: theirs.id, date: plan.week_starting, meal_type: "dinner" } }
    expect(response).to have_http_status(:not_found)
    post "/plan/recipes/#{theirs.id}"
    expect(response).to have_http_status(:not_found)
    expect(PlannedMeal.count).to eq(0)
  end
end
