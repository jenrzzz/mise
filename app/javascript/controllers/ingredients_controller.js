import { Controller } from "@hotwired/stimulus"

// Ticking ingredients off as you gather them. The rows are labels, so the
// checkboxes do their own toggling; CSS strikes out a checked one.
export default class extends Controller {
  static targets = ["checkbox", "clear"]

  connect() {
    this.update()
  }

  update() {
    if (this.hasClearTarget) this.clearTarget.hidden = !this.checkboxTargets.some(box => box.checked)
  }

  clearAll() {
    this.checkboxTargets.forEach(box => { box.checked = false })
    this.checkboxTargets[0]?.focus()
    this.update()
  }
}
