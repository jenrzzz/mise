# Which conversation a page is about: the kitchen's own, or the one on a
# recipe or a week's plan (?context_type=recipe&context_id=42).
module ChatContexts
  private

  def context_record
    case params[:context_type]
    when "recipe" then current_household.recipes.find_by(id: params[:context_id])
    when "meal_plan" then current_household.meal_plans.find_by(id: params[:context_id])
    end
  end

  def chat_path_for(session)
    return chat_path if session.context_type == "freeform"

    chat_path(context_type: session.context_type, context_id: session.context_id)
  end
end
