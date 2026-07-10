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

  disconnect() {
    if (this.timer) clearInterval(this.timer)
  }
}
