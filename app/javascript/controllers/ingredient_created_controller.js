import { Controller } from "@hotwired/stimulus"

// Dispatches an event when a new ingredient is created
// This is connected via Turbo Stream after successful ingredient creation
export default class extends Controller {
  static values = {
    id: Number,
    name: String
  }

  connect() {
    const chooser = window.currentIngredientSelect

    // Dispatch a custom event that ingredient-select controllers can listen to
    const event = new CustomEvent("ingredient:created", {
      bubbles: true,
      detail: {
        id: this.idValue,
        name: this.nameValue
      }
    })
    document.dispatchEvent(event)

    // Rows added later come from the form's templates: offer it there too
    document.querySelectorAll("template").forEach(template => {
      template.content.querySelectorAll('option[value="new"]').forEach(option => {
        option.before(new Option(this.nameValue, this.idValue))
      })
    })

    // Close the modal after showing success briefly
    setTimeout(() => {
      document.getElementById("ingredient-modal")?.remove()
      if (chooser?.isConnected) chooser.focus()
    }, 800)
  }
}
