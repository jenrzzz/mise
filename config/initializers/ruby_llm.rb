RubyLLM.configure do |config|
  config.anthropic_api_key = ENV["ANTHROPIC_API_KEY"].presence ||
    Rails.application.credentials.dig(:anthropic, :api_key)
  config.request_timeout = 120
end
