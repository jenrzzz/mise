class ApplicationController < ActionController::Base
  # A cookie session lasts this long from sign-in, however active it is.
  SESSION_TTL = 30.days

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Every page is the household's own: signed in through the OIDC provider
  # (SessionsController, docs/AUTH.md) or sent to do so.
  before_action :require_user!
  around_action :use_browser_time_zone
  helper_method :current_user

  private

  # "Today" is the kitchen's, not the server's: the page's script leaves the
  # browser's zone in a cookie (application.js).
  def use_browser_time_zone(&)
    zone = ActiveSupport::TimeZone[cookies[:time_zone].to_s] if cookies[:time_zone].present?
    Time.use_zone(zone || Time.zone, &)
  end

  def current_user
    return @current_user if defined?(@current_user)

    signed_in_at = session[:signed_in_at].to_i
    fresh = signed_in_at.positive? && Time.at(signed_in_at) > SESSION_TTL.ago
    @current_user = fresh ? User.find_by(id: session[:user_id]) : nil
  end

  def require_user!
    return if current_user

    session[:return_to] = request.fullpath if request.get? || request.head?
    respond_to do |format|
      format.json { render json: { error: "sign in first" }, status: :unauthorized }
      format.any { redirect_to login_path }
    end
  end

  def current_household
    current_user.household
  end
end
