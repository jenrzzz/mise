import { Controller } from "@hotwired/stimulus"

// Keeps the chat pinned to the newest message as messages append and the
// streaming bubble grows, unless the reader has scrolled back.
export default class extends Controller {
  static NEAR = 160

  connect() {
    this.pinned = true
    this.onScroll = () => {
      const page = document.documentElement
      this.pinned = page.scrollHeight - page.clientHeight - window.scrollY < this.constructor.NEAR
    }
    this.toBottom()
    window.addEventListener("scroll", this.onScroll, { passive: true })
    this.observer = new MutationObserver(changes => {
      // Your own message always comes into view.
      const spoke = changes.some(({ addedNodes }) => [...addedNodes].some(node => node.classList?.contains("chat-message-user")))
      if (spoke || this.pinned) this.toBottom()
    })
    this.observer.observe(this.element, { childList: true, subtree: true, characterData: true })
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    this.observer?.disconnect()
  }

  toBottom() {
    window.scrollTo({ top: document.documentElement.scrollHeight })
  }
}
