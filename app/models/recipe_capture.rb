# One AI capture attempt: the raw input the user pasted, and where the
# background extraction got to. The pending page subscribes to this record's
# Turbo stream; RecipeCaptureJob broadcasts a refresh when it resolves.
class RecipeCapture < ApplicationRecord
  belongs_to :household
  belongs_to :recipe, optional: true

  enum :status, { pending: "pending", completed: "completed", failed: "failed" }, default: :pending

  validates :input, presence: true

  # A job that hasn't answered in this long isn't going to.
  STALE = 15.minutes

  # What a recipe list says the chefs are up to: still reading, or failed in
  # the last hour.
  scope :current, -> {
    pending.where(created_at: STALE.ago..).or(failed.where(updated_at: 1.hour.ago..)).order(:created_at)
  }

  # Shared with the synchronous refine flow so both paths speak with one voice.
  def self.failure_message_for(error)
    case error
    when RecipeAI::Error then error.message
    when ActiveRecord::RecordInvalid then "The extracted recipe didn't hold together (#{error.record.errors.full_messages.to_sentence}). Try adding a bit more detail."
    when RubyLLM::Error then "The AI service hit a snag (#{error.class.name.demodulize}: #{error.message}). Give it another try in a moment."
    else "The AI service hit a snag (#{error.class.name.demodulize}). Give it another try in a moment."
    end
  end
end
