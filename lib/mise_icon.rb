# frozen_string_literal: true

require "vips"

# Mise's mark: three prep bowls seen from above — mise en place, everything in
# its place — cream on the app's terracotta, each holding something (herbs,
# spice, a sauce).
#
# Pure geometry, no fonts, so it rasterizes the same anywhere libvips has
# librsvg. Every icon the app ships is a variant of this one drawing;
# `bin/rails icons:generate` renders them all (lib/tasks/icons.rake).
module MiseIcon
  # Design coordinates; scaled at render time.
  CANVAS = 512

  # Brand palette (mirrors the :root variables in application.css).
  TERRACOTTA      = "#c75d3a" # --color-primary
  TERRACOTTA_DARK = "#a84d2e" # --color-primary-dark
  CREAM           = "#fdfbf7" # --color-cream
  CREAM_DARK      = "#f5f0e8" # --color-cream-dark
  HERB            = "#4a6741" # --color-secondary
  SPICE           = "#d4a03a" # --color-warning
  SAUCE           = TERRACOTTA_DARK

  # [cx, cy, r, filling]. Each bowl's far edge stays within 205px of the
  # centre, the maskable-icon safe zone, so the mark survives any mask.
  BOWLS = [
    [ 190, 290, 104, HERB ],
    [ 346, 176, 74, SPICE ],
    [ 362, 346, 56, SAUCE ]
  ].freeze

  def self.svg(background: :square, monochrome: false)
    return monochrome_svg if monochrome

    <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{CANVAS} #{CANVAS}" width="#{CANVAS}" height="#{CANVAS}">
        #{ground_element(background)}
        #{BOWLS.map { |bowl| bowl_elements(*bowl, shadow: background != :none) }.join("\n  ")}
      </svg>
    SVG
  end

  # A cream rim, a shaded well, and what's in it; on a ground, a soft shadow
  # down and to the right so the bowls sit on the counter.
  def self.bowl_elements(cx, cy, r, filling, shadow: true)
    [
      (%(<circle cx="#{cx + r * 0.08}" cy="#{cy + r * 0.1}" r="#{r}" fill="#{TERRACOTTA_DARK}" fill-opacity="0.55"/>) if shadow),
      %(<circle cx="#{cx}" cy="#{cy}" r="#{r}" fill="#{CREAM}"/>),
      %(<circle cx="#{cx}" cy="#{cy}" r="#{(r * 0.8).round(1)}" fill="#{CREAM_DARK}"/>),
      %(<circle cx="#{cx}" cy="#{cy + r * 0.04}" r="#{(r * 0.56).round(1)}" fill="#{filling}"/>)
    ].compact.join
  end
  private_class_method :bowl_elements

  def self.ground_element(background)
    case background
    when :none    then ""
    when :rounded then %(<rect width="#{CANVAS}" height="#{CANVAS}" rx="#{CANVAS * 0.22}" fill="#{TERRACOTTA}"/>)
    else               %(<rect width="#{CANVAS}" height="#{CANVAS}" fill="#{TERRACOTTA}"/>)
    end
  end
  private_class_method :ground_element

  # iOS's tinted appearance: grayscale on alpha, which the system colours.
  # Rims white, fillings knocked out to a ring so the bowls still read.
  def self.monochrome_svg
    rings = BOWLS.map do |cx, cy, r, _|
      %(<circle cx="#{cx}" cy="#{cy}" r="#{r}" fill="#ffffff"/>) +
        %(<circle cx="#{cx}" cy="#{cy}" r="#{(r * 0.8).round(1)}" fill="#000000"/>) +
        %(<circle cx="#{cx}" cy="#{cy + r * 0.04}" r="#{(r * 0.56).round(1)}" fill="#ffffff" fill-opacity="0.7"/>)
    end

    <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{CANVAS} #{CANVAS}" width="#{CANVAS}" height="#{CANVAS}">
        <defs><mask id="bowls">#{rings.join}</mask></defs>
        <rect width="#{CANVAS}" height="#{CANVAS}" fill="#ffffff" mask="url(#bowls)"/>
      </svg>
    SVG
  end

  # libvips refuses SVG input under some hardened configs (VIPS_BLOCK_UNTRUSTED);
  # this artwork is ours, so lift the block just while it loads.
  SVG_LOADER = "VipsForeignLoadSvg"

  def self.render(size:, opaque: false, **variant)
    image = with_svg_loader do
      Vips::Image.new_from_buffer(svg(**variant), "", scale: size.to_f / CANVAS).copy_memory
    end
    image = image.flatten(background: hex_to_rgb(TERRACOTTA)) if opaque && image.has_alpha?
    image
  end

  def self.write_png(path, size:, opaque: false, **variant)
    render(size: size, opaque: opaque, **variant).write_to_file(path.to_s, compression: 9)
    path
  end

  def self.with_svg_loader
    blocked = svg_loader_blocked?
    Vips.block(SVG_LOADER, false) if blocked
    yield
  ensure
    Vips.block(SVG_LOADER, true) if blocked
  end
  private_class_method :with_svg_loader

  def self.svg_loader_blocked?
    Vips::Image.new_from_buffer(%(<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>), "")
    false
  rescue Vips::Error
    true
  end
  private_class_method :svg_loader_blocked?

  def self.hex_to_rgb(hex)
    hex.delete("#").scan(/../).map { |pair| pair.to_i(16) }
  end
  private_class_method :hex_to_rgb
end
