class IngredientsController < ApplicationController
  def index
    @ingredients = Ingredient.order(:category, :name)
  end

  def new
    @ingredient = Ingredient.new
  end

  def create
    @ingredient = Ingredient.new(ingredient_params)

    respond_to do |format|
      if @ingredient.save
        format.turbo_stream { render turbo_stream: turbo_stream.update("ingredient-modal-messages", partial: "ingredients/created", locals: { ingredient: @ingredient }) }
        format.html { redirect_to ingredients_path, notice: "Ingredient created." }
      else
        format.turbo_stream { render turbo_stream: turbo_stream.update("ingredient-modal-messages", partial: "ingredients/errors", locals: { ingredient: @ingredient }), status: :unprocessable_entity }
        format.html { render :new, status: :unprocessable_entity }
      end
    end
  end

  private

  def ingredient_params
    params.require(:ingredient).permit(:name, :category, :default_unit, :pantry_staple)
  end
end
