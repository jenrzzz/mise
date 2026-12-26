module Api
  module V1
    #   GET   /api/v1/shopping_lists                  → { in_progress, completed }
    #   GET   /api/v1/shopping_lists/:id              → the list, its items, and the order sections go in
    #   PATCH /api/v1/shopping_lists/:id { status }   completed | active
    #   POST  /api/v1/meal_plans/:meal_plan_id/shopping_list   (re)build the week's list from its plan
    class ShoppingListsController < BaseController
      def self.shape(list)
        Sentinel::Serialize.shopping_list(list).merge("sections" => ShoppingItem::STORE_SECTIONS)
      end

      def index
        lists = current_household.shopping_lists.includes(:meal_plan, :shopping_items)
        render json: {
          in_progress: lists.in_progress.order(updated_at: :desc).map { |list| summary(list) },
          completed: lists.completed.order(updated_at: :desc).limit(10).map { |list| summary(list) }
        }
      end

      def show
        render json: self.class.shape(list)
      end

      def update
        case params[:status]
        when "completed" then list.complete!
        when "active" then list.activate!
        else return render_error("status is completed or active", :unprocessable_entity)
        end
        render json: self.class.shape(list)
      end

      def create
        meal_plan = current_household.meal_plans.find(params[:meal_plan_id])
        if meal_plan.planned_meals.with_recipe.none?
          return render_error("Plan a few meals first: there's nothing to shop for yet.", :unprocessable_entity)
        end

        render json: self.class.shape(ShoppingListGenerator.new(meal_plan).generate!), status: :created
      end

      private

      def list
        @list ||= current_household.shopping_lists.find(params[:id])
      end

      def summary(list)
        items = list.shopping_items
        { id: list.id, name: list.display_name, status: list.status, count: items.size,
          unchecked: items.count { |item| !item.checked }, updated_at: list.updated_at.utc.iso8601 }
      end
    end
  end
end
