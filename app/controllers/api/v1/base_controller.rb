module Api
  module V1
    # The JSON API the iOS app speaks (ios/, docs/API.md). Not a browser
    # endpoint: no cookie, no CSRF. Every request carries a device's key
    # (ApiKey), minted when its person signed in through AppSignInsController:
    #
    #   Authorization: Bearer mise_…
    #
    # Answers are the shapes hob's agents already get (Sentinel::Serialize).
    # Anything that isn't 2xx is { error }.
    class BaseController < ActionController::API
      before_action :authenticate!

      rescue_from ActiveRecord::RecordNotFound do
        render_error "not found", :not_found
      end
      rescue_from ActiveRecord::RecordInvalid do |e|
        render_error e.record.errors.full_messages.to_sentence, :unprocessable_entity
      end
      rescue_from ActionController::ParameterMissing do |e|
        render_error e.message, :bad_request
      end

      private

      attr_reader :current_user

      def authenticate!
        token = request.authorization.to_s[/\ABearer (.+)\z/, 1]
        key = ApiKey.authenticate(token)
        return render_error("sign in first", :unauthorized) if key.nil?

        key.used!
        @current_key = key
        @current_user = key.user
      end

      def current_household
        current_user.household
      end

      def shapes
        Sentinel::Serialize
      end

      def render_error(message, status)
        render json: { error: message }, status: status
      end

      def require_ai!
        return if AIGateway.configured?

        render_error "The chefs need an Anthropic API key first (ANTHROPIC_API_KEY on the server).", :service_unavailable
      end
    end
  end
end
