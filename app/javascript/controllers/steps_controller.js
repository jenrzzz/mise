import { Controller } from "@hotwired/stimulus"

// Cooking along: click a step (or press its number) to make it the current one.
export default class extends Controller {
  static targets = ["step"]

  setActive(event) {
    this.stepTargets.forEach(step => {
      const current = step === event.currentTarget
      step.classList.toggle("active", current)
      const number = step.querySelector(".step-number")
      if (current) number.setAttribute("aria-current", "step")
      else number.removeAttribute("aria-current")
    })
  }
}
