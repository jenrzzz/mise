# Every page wants a signed-in user (ApplicationController#require_user!).
# Controller specs get one unless tagged `signed_out: true`; request specs
# sign in through the developer form with `sign_in`, or take a device's key
# with `api_headers`.
module SignInHelpers
  def household
    @household ||= Household.first_or_create!(name: "My Household")
  end

  def cook
    @cook ||= User.create_with(household: household, name: "Jenner").find_or_create_by!(oidc_subject: "developer:Jenner")
  end

  def sign_in(name: "Jenner")
    post "/auth/developer/callback", params: { name: name }
  end

  def api_headers(user = cook)
    { "Authorization" => "Bearer #{ApiKey.rotate!(user: user, surface: 'app:spec')}", "Accept" => "application/json" }
  end
end

RSpec.configure do |config|
  config.include SignInHelpers

  config.before(:each, type: :controller) do |example|
    next if example.metadata[:signed_out]

    request.session[:user_id] = cook.id
    request.session[:signed_in_at] = Time.current.to_i
  end
end
