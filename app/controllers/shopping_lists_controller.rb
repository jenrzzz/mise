class ShoppingListsController < ApplicationController
  before_action :set_shopping_list, only: %i[show update]

  def index
    @in_progress = current_household.shopping_lists.in_progress.order(updated_at: :desc)
    @completed = current_household.shopping_lists.completed.order(updated_at: :desc).limit(10)
  end

  def show
    @items_by_section = @shopping_list.shopping_items.positioned.includes(:ingredient)
                                      .group_by(&:effective_section)
                                      .sort_by { |section, _| section_order(section) }
  end

  def update
    case params[:status]
    when "completed" then @shopping_list.complete!
    when "active" then @shopping_list.activate!
    end
    redirect_to @shopping_list
  end

  private

  def set_shopping_list
    @shopping_list = current_household.shopping_lists.find(params[:id])
  end

  def section_order(section)
    ShoppingItem::STORE_SECTIONS.index(section) || ShoppingItem::STORE_SECTIONS.size
  end
end
