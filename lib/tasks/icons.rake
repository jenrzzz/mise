# frozen_string_literal: true

# Regenerates every icon the app ships from the procedural artwork in
# lib/mise_icon.rb. Run after touching the artwork; the outputs are committed
# so production never needs librsvg.
#
#   bin/rails icons:generate
namespace :icons do
  desc "Render the web icons and the iOS app icon set from MiseIcon"
  task generate: :environment do
    require Rails.root.join("lib/mise_icon").to_s

    public_dir = Rails.root.join("public")
    ios_iconset = Rails.root.join("ios/Mise/Assets.xcassets/AppIcon.appiconset")
    written = []

    # Web: the favicon and PWA / Home Screen icon (iOS masks the PNG itself,
    # so it stays square and opaque).
    written << write_svg(public_dir.join("icon.svg"), MiseIcon.svg(background: :rounded))
    written << MiseIcon.write_png(public_dir.join("icon.png"), size: 512, opaque: true)

    # iOS app: one 1024pt universal icon with no alpha, plus the dark
    # (transparent ground) and tinted (grayscale on alpha) appearances.
    FileUtils.mkdir_p(ios_iconset)
    written << MiseIcon.write_png(ios_iconset.join("AppIcon.png"), size: 1024, opaque: true)
    written << MiseIcon.write_png(ios_iconset.join("AppIcon-Dark.png"), size: 1024, background: :none)
    written << MiseIcon.write_png(ios_iconset.join("AppIcon-Tinted.png"), size: 1024, monochrome: true)

    written.each { |path| puts "  wrote #{Pathname(path).relative_path_from(Rails.root)}" }
  end

  def write_svg(path, source)
    File.write(path, source)
    path
  end
end
