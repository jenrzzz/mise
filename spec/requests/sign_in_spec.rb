require "rails_helper"

# docs/AUTH.md: the site behind a sign-in, and the iOS app trading a browser
# sign-in for a key of its own.
RSpec.describe "Signing in", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:verifier) { SecureRandom.urlsafe_base64(48) }
  let(:challenge) { Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false) }
  let(:app_params) do
    { redirect_uri: "mise://signed-in", state: "abc", code_challenge: challenge, code_challenge_method: "S256", device: "Jenner's iPhone" }
  end

  def code_from(response)
    Rack::Utils.parse_query(URI(response.location).query)
  end

  describe "the site" do
    it "sends a stranger to sign in, and back to where they were going" do
      get plan_path
      expect(response).to redirect_to(login_path)

      sign_in
      expect(response).to redirect_to(plan_path)
      get plan_path
      expect(response).to have_http_status(:ok)
    end

    it "makes the user on their first sign-in and reuses them after" do
      expect { sign_in(name: "Tessa") }.to change(User, :count).by(1)
      expect { sign_in(name: "Tessa") }.not_to change(User, :count)
      expect(User.last).to have_attributes(name: "Tessa", oidc_subject: "developer:Tessa", household: Household.first)
    end

    it "ends a session after its time" do
      sign_in
      travel_to(31.days.from_now) do
        get recipes_path
        expect(response).to redirect_to(login_path)
      end
    end

    it "signs out" do
      sign_in
      post logout_path
      get recipes_path
      expect(response).to redirect_to(login_path)
    end

    it "leaves hob's door and the health check alone" do
      get "/up"
      expect(response).to have_http_status(:ok)
      get "/hob/capabilities"
      expect(response).to have_http_status(:ok)
    end
  end

  describe "the app" do
    it "asks for a sign-in first, then for a yes, then hands back a code only its verifier redeems" do
      get app_sign_in_path(app_params)
      expect(response).to redirect_to(login_path)
      sign_in
      expect(URI(response.location).path).to eq("/app/sign_in")

      get app_sign_in_path(app_params)
      expect(response.body).to include("Jenner&#39;s iPhone")

      post app_sign_in_path, params: app_params
      back = code_from(response)
      expect(response.location).to start_with("mise://signed-in?")
      expect(back["state"]).to eq("abc")

      post api_v1_app_sessions_path, params: { code: back["code"], code_verifier: verifier }, as: :json
      expect(response).to have_http_status(:created)
      key = response.parsed_body
      expect(key).to include("name" => "Jenner", "surface" => "app:Jenner's iPhone")

      get api_v1_session_path, headers: { "Authorization" => "Bearer #{key['key']}" }
      expect(response.parsed_body).to include("household" => "My Household", "user" => include("name" => "Jenner"))

      post api_v1_app_sessions_path, params: { code: back["code"], code_verifier: verifier }, as: :json
      expect(response).to have_http_status(:bad_request)
    end

    it "burns a code offered with the wrong verifier" do
      sign_in
      post app_sign_in_path, params: app_params
      code = code_from(response)["code"]

      post api_v1_app_sessions_path, params: { code: code, code_verifier: "not-it" }, as: :json
      expect(response).to have_http_status(:bad_request)
      post api_v1_app_sessions_path, params: { code: code, code_verifier: verifier }, as: :json
      expect(response).to have_http_status(:bad_request)
      expect(ApiKey.count).to eq(0)
    end

    it "refuses a code past its two minutes" do
      sign_in
      post app_sign_in_path, params: app_params
      code = code_from(response)["code"]

      travel_to(3.minutes.from_now) do
        post api_v1_app_sessions_path, params: { code: code, code_verifier: verifier }, as: :json
        expect(response).to have_http_status(:bad_request)
      end
    end

    it "sends the code nowhere but the app" do
      sign_in
      get app_sign_in_path(app_params.merge(redirect_uri: "https://evil.example/cb"))
      expect(response).to have_http_status(:bad_request)
      post app_sign_in_path, params: app_params.merge(redirect_uri: "https://evil.example/cb")
      expect(response).to have_http_status(:bad_request)
      expect(SignInGrant.count).to eq(0)
    end

    it "goes back with a no when cancelled" do
      sign_in
      post app_sign_in_path, params: app_params.merge(cancel: 1)
      expect(code_from(response)).to eq("error" => "access_denied", "state" => "abc")
    end

    it "replaces a device's key when it signs in again, and drops it on sign-out" do
      first = api_headers
      second = api_headers
      get api_v1_session_path, headers: first
      expect(response).to have_http_status(:unauthorized)

      delete api_v1_session_path, headers: second
      expect(response).to have_http_status(:no_content)
      get api_v1_session_path, headers: second
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
