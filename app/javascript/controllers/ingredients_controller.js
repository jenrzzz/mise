import { Controller } from "@hotwired/stimulus"

// Handles ingredient checking for mise en place
// Toggle ingredients as you gather them before cooking
export default class extends Controller {
  static targets = ["item", "checkbox"]

  toggle(event) {
    // Find the item that was clicked
    const item = event.currentTarget
    const checkbox = item.querySelector('[data-ingredients-target="checkbox"]')

    if (checkbox) {
      // Toggle the checkbox
      checkbox.checked = !checkbox.checked

      // Toggle the visual checked state
      item.classList.toggle("checked", checkbox.checked)
    }
  }

  clearAll() {
    this.itemTargets.forEach(item => {
      item.classList.remove("checked")
    })

    this.checkboxTargets.forEach(checkbox => {
      checkbox.checked = false
    })
  }
}
