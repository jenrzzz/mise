# Signing in (docs/AUTH.md). The household's OIDC provider (Pocket ID) says
# who someone is. Without an issuer configured, development and test get
# OmniAuth's developer form instead, which signs in as whatever name is
# typed; production gets nothing, and SessionsController says so.
OmniAuth.config.logger = Rails.logger
OmniAuth.config.allowed_request_methods = %i[post]

Rails.application.config.middleware.use OmniAuth::Builder do
  issuer = ENV["MISE_OIDC_ISSUER"].presence
  if issuer
    provider :openid_connect,
             name: :oidc,
             issuer: issuer,
             discovery: true,
             scope: %i[openid profile email],
             response_type: :code,
             pkce: true,
             # mise answers on more than one host: come back to the one asked.
             # Each host's /auth/oidc/callback is registered at the provider.
             setup: ->(env) {
               base = Rack::Request.new(env).base_url
               env["omniauth.strategy"].options.client_options.redirect_uri = "#{base}/auth/oidc/callback"
             },
             client_options: {
               identifier: ENV["MISE_OIDC_CLIENT_ID"],
               secret: ENV["MISE_OIDC_CLIENT_SECRET"]
             }
  elsif Rails.env.local?
    provider :developer, fields: %i[name], uid_field: :name
  end
end
