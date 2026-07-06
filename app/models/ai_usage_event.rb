class AIUsageEvent < ApplicationRecord
  belongs_to :household, optional: true

  validates :surface, :role, :model, presence: true

  scope :recent, -> { order(created_at: :desc) }
  scope :for_role, ->(role) { where(role: role) }

  def total_tokens
    input_tokens.to_i + output_tokens.to_i
  end
end
