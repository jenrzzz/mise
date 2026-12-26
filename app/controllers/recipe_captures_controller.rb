# Progress/result page for an async AI capture. While the job runs, the page
# subscribes to the capture's Turbo stream; the job broadcasts a refresh when
# it resolves and this action routes to the right destination.
class RecipeCapturesController < ApplicationController
  def show
    @capture = current_household.recipe_captures.find(params[:id])

    if @capture.completed?
      redirect_to @capture.recipe, notice: "Recipe captured. Give it a once-over — you can refine anything below."
    elsif @capture.failed?
      flash.now[:alert] = @capture.error_message
      @household = current_household
      @recipe = @household.recipes.build(servings: 4)
      @manual = false
      @input = @capture.input
      render "recipes/new", status: :unprocessable_entity
    end
  end
end
