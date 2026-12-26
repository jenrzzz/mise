module Api
  module V1
    # The app trades the one-time code from its browser sign-in
    # (AppSignInsController) for a key. No key yet, so no bearer auth: the
    # code and its PKCE verifier are the credential.
    #
    #   POST /api/v1/app_sessions { code, code_verifier }
    #     → 201 { key, name, surface }   the key is shown once
    #     → 400 { error }                the code is spent either way
    class AppSessionsController < BaseController
      skip_before_action :authenticate!
      rate_limit to: 20, within: 1.minute

      def create
        token, grant = SignInGrant.redeem!(code: params.require(:code), code_verifier: params[:code_verifier])
        render json: { key: token, name: grant.user.name, surface: grant.surface }, status: :created
      rescue SignInGrant::Invalid => e
        render_error e.message, :bad_request
      end
    end
  end
end
