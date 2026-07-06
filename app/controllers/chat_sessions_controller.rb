class ChatSessionsController < ApplicationController
  def show
    @chat_session = ChatSession.for_context(current_household, context_record)
  end

  private

  def context_record
    case params[:context_type]
    when "recipe" then current_household.recipes.find_by(id: params[:context_id])
    when "meal_plan" then current_household.meal_plans.find_by(id: params[:context_id])
    end
  end
end
