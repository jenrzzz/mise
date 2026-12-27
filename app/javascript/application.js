// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import { Turbo } from "@hotwired/turbo-rails"
import "controllers"

// A disabled button drops the keyboard's place on the page; aria-disabled
// stops a second press without that.
Turbo.config.forms.submitter = "aria-disabled"

// The kitchen's time zone, so the server knows which day "today" is here
// (ApplicationController#use_browser_time_zone).
document.cookie = `time_zone=${encodeURIComponent(Intl.DateTimeFormat().resolvedOptions().timeZone)}; path=/; max-age=31536000; SameSite=Lax`
