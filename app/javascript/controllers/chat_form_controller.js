import { Controller } from "@hotwired/stimulus"

// Ready to type where there is a keyboard. On a phone, focusing would throw
// the on-screen keyboard over the conversation.
export default class extends Controller {
  static targets = ["input"]

  connect() {
    if (window.matchMedia("(hover: hover) and (pointer: fine)").matches) this.inputTarget.focus({ preventScroll: true })
  }
}
