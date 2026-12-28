# Cooking several recipes at once: /cook?recipes=3,1,2. The page keeps its own
# place (steps, ticks, timers) in the browser; the URL is the whole of it here.
class CooksController < ApplicationController
  def show
    ids = Cook.ids(params[:recipes])
    # The "add a dish" form: the same cook, with one more.
    if params[:add].present?
      return redirect_to cook_path(recipes: Cook.ids([ *ids, params[:add] ]).join(","))
    end

    @cook = Cook.new(current_household, ids)
    @others = current_household.recipes.where.not(id: @cook.ids).order(:title)
  end
end
