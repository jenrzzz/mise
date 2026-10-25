module ApplicationHelper
  # Only http(s) URLs are safe to render as a clickable href; anything else
  # (e.g. a javascript: URI) could execute script if it ended up in source_url.
  def safe_http_url(url)
    return nil if url.blank?

    uri = URI.parse(url)
    uri.to_s if uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    nil
  end

  # Inside the iOS app (ios/), whose web views append "MiseShell/<version>" to
  # the user agent. The app draws its own tab bar, so the layout drops the web
  # navigation (see html.mise-shell in application.css).
  def mise_shell?
    request.user_agent.to_s.include?("MiseShell/")
  end

  # Context-appropriate conversation starters for the companion chat
  def quick_prompts_for(chat_session)
    case chat_session.context_type
    when "recipe"
      [
        "Could this be dairy-free?",
        "What should I serve with it?",
        "Walk me through the tricky parts",
        "Scale it for meal prep"
      ]
    when "meal_plan"
      [
        "How balanced is this week?",
        "What can I batch-prep on Sunday?",
        "Fill in the empty dinners"
      ]
    else
      [
        "What should I make tonight?",
        "Give me 3 meals I can prep Sunday",
        "Something fast I can cook one-handed",
        "Help me use what I've got"
      ]
    end
  end
end
