# After the web server boots, tell hob to re-read mise's manifest (docs/HOB.md,
# *Signing*): a capability a deploy added reaches hob, and a rotation hob
# started learns it has landed. Only the server announces, only once hob has
# handed mise its plugin key, and never so that a failure stops the boot.
Rails.application.config.after_initialize do
  next unless Rails.env.production? && defined?(Rails::Server) && Sentinel.signing?

  Sentinel.revision
  Thread.new do
    sleep 10 # hob fetches the manifest back; let the server be listening first
    Sentinel::Announcement.call
  rescue StandardError => e
    Rails.logger.warn("sentinel: could not announce to hob: #{e.class}: #{e.message}")
  end
end
