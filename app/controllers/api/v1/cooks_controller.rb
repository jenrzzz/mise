module Api
  module V1
    #   GET /api/v1/cook?recipes=3,1,2   → { dishes: [{ recipe, minutes, start_after_minutes }], longest_minutes }
    #
    # Several recipes to cook at once, in the order asked for. A dish starts
    # `start_after_minutes` after the longest one for them all to be ready
    # together (null when its recipe doesn't say how long it takes). Ids that
    # aren't the household's are left out.
    class CooksController < BaseController
      def show
        cook = Cook.new(current_household, Cook.ids(params[:recipes]))
        render json: {
          dishes: cook.dishes.map do |dish|
            { recipe: shapes.recipe(dish.recipe), minutes: dish.minutes, start_after_minutes: dish.start_after }
          end,
          longest_minutes: cook.longest_minutes
        }
      end
    end
  end
end
