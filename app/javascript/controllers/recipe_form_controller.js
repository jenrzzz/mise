import { Controller } from "@hotwired/stimulus"

// Handles recipe form interactions
export default class extends Controller {
  connect() {
    // Initialize tag checkboxes
    this.initTagCheckboxes()
  }

  initTagCheckboxes() {
    // Make filter chips work as toggle checkboxes
    const chips = this.element.querySelectorAll(".filter-chips label")
    chips.forEach(chip => {
      const checkbox = chip.querySelector("input[type=checkbox]")
      if (checkbox) {
        // Set initial state
        if (checkbox.checked) {
          chip.classList.add("active")
        }

        // Listen for changes
        checkbox.addEventListener("change", () => {
          chip.classList.toggle("active", checkbox.checked)
        })
      }
    })
  }
}
