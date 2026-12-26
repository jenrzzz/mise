# Signing in to the site. OmniAuth (config/initializers/omniauth.rb) runs the
# OIDC dance with the household's provider and hands the result to #create;
# whoever the provider vouches for gets a session (User.from_sign_in).
class SessionsController < ApplicationController
  layout "session"
  skip_before_action :require_user!
  # The provider's redirect carries state, nonce and PKCE; OmniAuth checks
  # those. The developer form posts here without a Rails token.
  skip_forgery_protection only: :create

  def new
    return redirect_to root_path if current_user

    @provider = provider
    render status: :service_unavailable if @provider.nil?
  end

  def create
    user = User.from_sign_in(request.env["omniauth.auth"])
    return_to = session[:return_to].to_s
    reset_session
    session[:user_id] = user.id
    session[:signed_in_at] = Time.current.to_i
    # Back to where sign-in interrupted: a path on this host, nothing else.
    redirect_to return_to.match?(%r{\A/(?![/\\])}) ? return_to : root_path
  end

  def failure
    flash[:alert] = "Sign-in failed: #{params[:message].to_s.humanize.presence || 'unknown error'}"
    redirect_to login_path
  end

  def destroy
    reset_session
    redirect_to login_path, notice: "Signed out."
  end

  private

  # Which sign-in the initializer set up; none in a production without an issuer.
  def provider
    if ENV["MISE_OIDC_ISSUER"].present? then "oidc"
    elsif Rails.env.local? then "developer"
    end
  end
end
