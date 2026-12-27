class ShoppingItemsController < ApplicationController
  before_action :set_shopping_list

  def create
    item = @shopping_list.shopping_items.build(item_params)
    item.position = (@shopping_list.shopping_items.maximum(:position) || 0) + 1

    if item.save
      redirect_to @shopping_list
    else
      redirect_to @shopping_list, alert: item.errors.full_messages.to_sentence
    end
  end

  def update
    @item = @shopping_list.shopping_items.find(params[:id])
    @item.toggle_checked!

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @shopping_list }
    end
  end

  def destroy
    @item = @shopping_list.shopping_items.find(params[:id])
    @item.destroy

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @shopping_list }
    end
  end

  private

  def set_shopping_list
    @shopping_list = current_household.shopping_lists.find(params[:shopping_list_id])
  end

  def item_params
    params.require(:shopping_item).permit(:name, :quantity, :unit, :store_section, :notes)
  end
end
