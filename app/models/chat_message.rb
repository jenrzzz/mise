class ChatMessage < ApplicationRecord
  ROLES = %w[user assistant event].freeze
  SPEAKERS = %w[saffron maggie].freeze

  belongs_to :chat_session, touch: true

  validates :role, presence: true, inclusion: { in: ROLES }
  validates :speaker, inclusion: { in: SPEAKERS }, allow_nil: true
  validates :content, presence: true

  scope :conversational, -> { where(role: %w[user assistant]) }

  def persona
    Companions::PERSONAS[speaker&.to_sym]
  end
end
