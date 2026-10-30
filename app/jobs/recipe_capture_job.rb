# Runs the AI extraction off the request cycle — a capture can take well over
# a minute, which blew past the proxy's write timeout when done inline.
class RecipeCaptureJob < ApplicationJob
  queue_as :default

  def perform(recipe_capture_id)
    capture = RecipeCapture.find(recipe_capture_id)
    return unless capture.pending?

    begin
      data = RecipeAI::Extractor.new.extract(capture.input)
      recipe = RecipeAI::Builder.new(capture.household).create!(data)
      capture.update!(status: :completed, recipe: recipe)
    rescue RecipeAI::Error, RubyLLM::Error, ActiveRecord::RecordInvalid => e
      Rails.logger.error("RecipeCaptureJob failed: #{e.class} #{e.message}")
      capture.update!(status: :failed, error_message: RecipeCapture.failure_message_for(e))
    rescue StandardError => e
      Rails.logger.error("RecipeCaptureJob failed: #{e.class} #{e.message}")
      capture.update!(status: :failed, error_message: RecipeCapture.failure_message_for(e))
    ensure
      Turbo::StreamsChannel.broadcast_refresh_to(capture)
    end
  end
end
