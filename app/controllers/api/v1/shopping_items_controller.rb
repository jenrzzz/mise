module Api
  module V1
    # Each answers with the whole list as it now stands. Checking says which
    # way, so a retry after a dropped connection can't undo it.
    #
    #   POST   /api/v1/shopping_lists/:shopping_list_id/items { name, quantity, unit, section, notes }
    #   PATCH  /api/v1/shopping_lists/:shopping_list_id/items/:id { checked }
    #   DELETE /api/v1/shopping_lists/:shopping_list_id/items/:id
    class ShoppingItemsController < BaseController
      before_action { @list = current_household.shopping_lists.find(params[:shopping_list_id]) }

      def create
        attributes = params.permit(:name, :quantity, :unit, :notes).merge(store_section: params[:section].presence)
        @list.shopping_items.create!(attributes.merge(position: (@list.shopping_items.maximum(:position) || 0) + 1))
        render_list :created
      end

      def update
        item = @list.shopping_items.find(params[:id])
        return render_error("checked is true or false", :unprocessable_entity) unless [ true, false ].include?(params[:checked])

        item.update!(checked: params[:checked])
        render_list
      end

      def destroy
        @list.shopping_items.find(params[:id]).destroy
        render_list
      end

      private

      def render_list(status = :ok)
        render json: ShoppingListsController.shape(@list.reload), status: status
      end
    end
  end
end
