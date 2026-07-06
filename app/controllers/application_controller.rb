class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private

  # For MVP, a single default household; later this comes from authentication
  def current_household
    @current_household ||= Household.first_or_create!(name: "My Household")
  end
end
