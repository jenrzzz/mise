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

  ICONS = {
    recipes: '<path d="M12 7v13M3 5.5A1.5 1.5 0 0 1 4.5 4H8a4 4 0 0 1 4 4 4 4 0 0 1 4-4h3.5A1.5 1.5 0 0 1 21 5.5v11a1.5 1.5 0 0 1-1.5 1.5H15a3 3 0 0 0-3 2 3 3 0 0 0-3-2H4.5A1.5 1.5 0 0 1 3 16.5z"/>',
    plan: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M8 3v4M16 3v4M3 10h18"/>',
    shop: '<circle cx="9" cy="20" r="1.25"/><circle cx="18" cy="20" r="1.25"/><path d="M2 3h2.5l2.6 12.2a1.5 1.5 0 0 0 1.5 1.2h9a1.5 1.5 0 0 0 1.5-1.2L20.5 7H5.4"/>',
    chat: '<path d="M21 12a8 8 0 0 1-8 8H4l1.9-3.300A8 8 0 1 1 21 12z"/>',
    sign_out: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>'
  }.freeze

  # A line icon in the text's colour, so the current tab's icon lights up too.
  def icon(name)
    tag.svg(ICONS.fetch(name).html_safe, viewBox: "0 0 24 24", width: 24, height: 24, fill: "none", stroke: "currentColor",
            "stroke-width": 1.75, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": true)
  end

  # The site's four places, and which one this page is in.
  def nav_places
    [
      [ :recipes, "Recipes", recipes_path, %w[recipes recipe_captures ingredients cooks] ],
      [ :plan, "Plan", plan_path, %w[meal_plans] ],
      [ :shop, "Shop", shopping_lists_path, %w[shopping_lists] ],
      [ :chat, "Chat", chat_path, %w[chat_sessions chat_archives] ]
    ].map { |key, label, path, controllers| [ key, label, path, controllers.include?(controller_name) ] }
  end

  # 45 → "45 min", 95 → "1 hr 35 min"
  def minutes_text(minutes)
    hours, rest = minutes.divmod(60)
    [ ("#{hours} hr" if hours.positive?), ("#{rest} min" if rest.positive? || hours.zero?) ].compact.join(" ")
  end

  # The recipes a day's meal has, when there are enough to cook together:
  # { "dinner" => [roast, potatoes, salad] }
  def cook_together(meals)
    meals.select(&:has_recipe?).group_by(&:meal_type).transform_values { |group| group.map(&:recipe).uniq }
         .select { |_, recipes| recipes.many? }
  end

  def tag_class(tag)
    %w[dietary effort].include?(tag.category) ? "tag tag-#{tag.category}" : "tag"
  end

  # The companions write a little Markdown: bold, italics, lists, headings.
  # Everything is escaped first, so the only tags are the ones made here.
  def companion_text(text)
    blocks = text.to_s.strip.split(/\n{2,}/).flat_map do |block|
      block.lines(chomp: true).slice_when { |a, b| line_kind(a) != line_kind(b) }.map { |lines| companion_block(lines) }
    end
    safe_join(blocks)
  end

  # A message, sent along with what its conversation is about.
  def say_path(chat_session)
    context = chat_session.context_type == "freeform" ? {} : { context_type: chat_session.context_type, context_id: chat_session.context_id }
    chat_session_chat_messages_path(chat_session, context)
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

  private

  LINE_KINDS = { ul: /\A\s*[-*•]\s+/, ol: /\A\s*\d+[.)]\s+/, heading: /\A\s*\#{1,6}\s+/ }.freeze

  def line_kind(line)
    LINE_KINDS.find { |_, pattern| line.match?(pattern) }&.first || :p
  end

  def companion_block(lines)
    kind = line_kind(lines.first)
    texts = lines.map { |line| companion_inline(kind == :p ? line : line.sub(LINE_KINDS[kind], "")) }
    case kind
    when :ul then tag.ul(safe_join(texts.map { |text| tag.li(text) }))
    when :ol then tag.ol(safe_join(texts.map { |text| tag.li(text) }), start: lines.first[/\d+/])
    when :heading then safe_join(texts.map { |text| tag.p(tag.strong(text)) })
    else tag.p(safe_join(texts, tag.br))
    end
  end

  def companion_inline(line)
    ERB::Util.html_escape(line).to_str
             .gsub(/\*\*(.+?)\*\*/, '<strong>\1</strong>')
             .gsub(/(?<![\w*])\*(?!\s)([^*]+?)(?<!\s)\*(?![\w*])/, '<em>\1</em>')
             .html_safe
  end
end
