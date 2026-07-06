import { Controller } from "@hotwired/stimulus"

// Dispatches an event when a new ingredient is created
// This is connected via Turbo Stream after successful ingredient creation
export default class extends Controller {
  static values = {
    id: Number,
    name: String
  }

  connect() {
    // Dispatch a custom event that ingredient-select controllers can listen to
    const event = new CustomEvent("ingredient:created", {
      bubbles: true,
      detail: {
        id: this.idValue,
        name: this.nameValue
      }
    })
    document.dispatchEvent(event)

    // Close the modal after showing success briefly
    setTimeout(() => {
      const modal = document.getElementById("ingredient-modal")
      if (modal) modal.remove()
    }, 800)
  }
}
