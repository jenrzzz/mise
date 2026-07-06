import { Controller } from "@hotwired/stimulus"

// Keeps the chat pinned to the newest message as messages append and the
// streaming bubble grows.
export default class extends Controller {
  connect() {
    this.scrollToBottom()
    this.observer = new MutationObserver(() => this.scrollToBottom())
    this.observer.observe(this.element, { childList: true, subtree: true, characterData: true })
  }

  disconnect() {
    if (this.observer) this.observer.disconnect()
  }

  scrollToBottom() {
    this.element.lastElementChild?.scrollIntoView({ block: "end", behavior: "smooth" })
  }
}
