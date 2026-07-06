class ChatSession < ApplicationRecord
  CONTEXT_TYPES = %w[freeform recipe meal_plan].freeze

  belongs_to :household
  has_many :chat_messages, dependent: :destroy

  validates :context_type, presence: true, inclusion: { in: CONTEXT_TYPES }

  scope :recent, -> { order(updated_at: :desc) }

  def self.for_context(household, context)
    case context
    when Recipe
      household.chat_sessions.find_or_create_by!(context_type: "recipe", context_id: context.id)
    when MealPlan
      household.chat_sessions.find_or_create_by!(context_type: "meal_plan", context_id: context.id)
    else
      household.chat_sessions.find_or_create_by!(context_type: "freeform", context_id: nil)
    end
  end

  def context
    case context_type
    when "recipe" then Recipe.find_by(id: context_id)
    when "meal_plan" then MealPlan.find_by(id: context_id)
    end
  end

  def display_title
    return title if title.present?

    case context_type
    when "recipe" then context ? "About #{context.title}" : "About a recipe"
    when "meal_plan" then context ? "About the #{context}" : "About a meal plan"
    else "Kitchen chat"
    end
  end

  def ordered_messages
    chat_messages.order(:created_at, :id)
  end
end
