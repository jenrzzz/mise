module Api
  module V1
    #   GET /api/v1/plan(/:week)   → the week holding that date (default today), every day of it
    class PlansController < BaseController
      def show
        week = params[:week].present? ? Date.iso8601(params[:week]) : Date.current
        plan = current_household.meal_plans.find_or_create_by!(week_starting: week.beginning_of_week(:monday))
        render json: shapes.plan(plan)
      rescue Date::Error
        render_error "week is a date like 2026-07-13", :unprocessable_entity
      end
    end
  end
end
