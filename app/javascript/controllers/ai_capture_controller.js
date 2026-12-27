import { Controller } from "@hotwired/stimulus"

// Loading state for AI-backed forms (capture + refine): disables the submit
// button and cycles through cooking-flavored status messages while we wait.
export default class extends Controller {
  static targets = ["submit", "status", "statusText"]
  static values = {
    messages: { type: Array, default: ["Working on it…"] },
    interval: { type: Number, default: 2500 },
    autostart: { type: Boolean, default: false }
  }

  connect() {
    if (this.autostartValue) this.start()
    // Coming back with the back button finds the form ready, not mid-send.
    this.reset = this.reset.bind(this)
    document.addEventListener("turbo:before-cache", this.reset)
  }

  start() {
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = true
      this.submitTarget.setAttribute("aria-busy", "true")
    }
    if (this.hasStatusTarget) this.statusTarget.hidden = false

    this.index = 0
    this.showMessage()
    this.timer = setInterval(() => this.showMessage(), this.intervalValue)
  }

  showMessage() {
    if (!this.hasStatusTextTarget || this.messagesValue.length === 0) return
    this.statusTextTarget.textContent = this.messagesValue[this.index % this.messagesValue.length]
    this.index += 1
  }

  reset() {
    clearInterval(this.timer)
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = false
      this.submitTarget.removeAttribute("aria-busy")
      if (this.hasStatusTarget) this.statusTarget.hidden = true
    }
  }

  disconnect() {
    clearInterval(this.timer)
    document.removeEventListener("turbo:before-cache", this.reset)
  }
}
