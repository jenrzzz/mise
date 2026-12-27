class ChatSession < ApplicationRecord
  CONTEXT_TYPES = %w[freeform recipe meal_plan].freeze
  # Where a session came from: the kitchen chat in the app, or a
  # consultation an agent opened through hob's sentinel (docs/HOB.md).
  APP = "app".freeze
  SOURCE_FORMAT = /\A(app|hob:[a-z0-9._-]+)\z/

  belongs_to :household
  has_many :chat_messages, dependent: :destroy

  validates :context_type, presence: true, inclusion: { in: CONTEXT_TYPES }
  validates :source, presence: true, format: { with: SOURCE_FORMAT }

  scope :recent, -> { order(updated_at: :desc) }
  scope :app, -> { where(source: APP) }
  scope :consultations, -> { where("source LIKE 'hob:%'") }
  scope :current, -> { where(archived_at: nil) }
  scope :archived, -> { where.not(archived_at: nil).order(archived_at: :desc, id: :desc) }
  # With what a list of conversations tells them apart by.
  scope :with_opening, -> {
    select(arel_table[Arel.star],
           "(SELECT content FROM chat_messages WHERE chat_session_id = chat_sessions.id AND role = 'user' ORDER BY created_at, id LIMIT 1) AS opening",
           "(SELECT COUNT(*) FROM chat_messages WHERE chat_session_id = chat_sessions.id AND role <> 'event') AS message_count")
  }

  # The app's one current session per context: a new one once the last has
  # been archived or cleared. A consultation never comes back
  # from here, whatever context it was opened on.
  def self.for_context(household, context)
    case context
    when Recipe
      household.chat_sessions.app.current.find_or_create_by!(context_type: "recipe", context_id: context.id)
    when MealPlan
      household.chat_sessions.app.current.find_or_create_by!(context_type: "meal_plan", context_id: context.id)
    else
      household.chat_sessions.app.current.find_or_create_by!(context_type: "freeform", context_id: nil)
    end
  end

  # A fresh session for an agent's consultation, on the same contexts the
  # app's chat has, remembered so the agent can carry the conversation on.
  def self.open_consultation(household, agent:, context: nil, title: nil)
    context_type, context_id = case context
    when Recipe then [ "recipe", context.id ]
    when MealPlan then [ "meal_plan", context.id ]
    else [ "freeform", nil ]
    end
    household.chat_sessions.create!(context_type: context_type, context_id: context_id, source: "hob:#{agent}", title: title)
  end

  def archived?
    archived_at.present?
  end

  # Put away as it stands, under the name it has now: its recipe may be
  # renamed or deleted later. A conversation nobody has started stays put.
  def archive!
    return if archived? || chat_messages.none?

    update!(archived_at: Time.current, title: display_title)
  end

  # Back to being its context's conversation. The one that was takes its
  # place in the archive.
  def restore!
    return unless archived?

    transaction do
      household.chat_sessions.app.current.where(context_type: context_type, context_id: context_id).find_each do |session|
        session.chat_messages.none? ? session.destroy! : session.archive!
      end
      update!(archived_at: nil, title: nil)
    end
  end

  # There is still something for it to be about.
  def restorable?
    archived? && (context_type == "freeform" || context.present?)
  end

  def consultation?
    source.start_with?("hob:")
  end

  # The agent a consultation belongs to; nil for the app's own sessions.
  def agent
    source.delete_prefix("hob:") if consultation?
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

  # A reply that hasn't come in this long isn't coming.
  PATIENCE = 5.minutes

  # Someone has spoken and the companions haven't answered yet.
  def replying?
    last = ordered_messages.last
    last&.role == "user" && last.created_at > PATIENCE.ago
  end

  def ordered_messages
    chat_messages.order(:created_at, :id)
  end
end
