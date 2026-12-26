# The sign-in cookie outlives the browser: a kitchen tablet stays signed in.
# ApplicationController::SESSION_TTL is what actually ends a session.
Rails.application.config.session_store :cookie_store, key: "_mise_session", expire_after: 30.days,
                                                      secure: Rails.env.production?
