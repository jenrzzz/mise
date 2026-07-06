import { Controller } from "@hotwired/stimulus"

// Handles dynamic nested fields (add/remove) for ingredients and steps
export default class extends Controller {
  static targets = ["container", "template", "field", "destroy", "number"]

  add(event) {
    event.preventDefault()

    // Get the template
    const template = this.templateTarget
    const content = template.innerHTML

    // Replace NEW_RECORD placeholder with a unique timestamp
    const uniqueId = new Date().getTime()
    const newContent = content.replace(/NEW_RECORD/g, uniqueId)

    // Insert the new field
    this.containerTarget.insertAdjacentHTML("beforeend", newContent)

    // Update position numbers
    this.updatePositions()

    // Focus the first input in the new field
    const newField = this.containerTarget.lastElementChild
    const firstInput = newField.querySelector("input:not([type=hidden]), select, textarea")
    if (firstInput) {
      firstInput.focus()
    }
  }

  remove(event) {
    event.preventDefault()

    const field = event.target.closest("[data-nested-fields-target='field']")
    if (!field) return

    // If this is a persisted record, mark it for destruction
    const destroyInput = field.querySelector("[data-nested-fields-target='destroy']")
    if (destroyInput && destroyInput.value !== "") {
      destroyInput.value = "1"
      field.style.display = "none"
    } else {
      // New record, just remove from DOM
      field.remove()
    }

    // Update position numbers
    this.updatePositions()
  }

  updatePositions() {
    // Find all visible fields and update their position
    const visibleFields = Array.from(this.fieldTargets).filter(
      field => field.style.display !== "none"
    )

    visibleFields.forEach((field, index) => {
      const position = index + 1

      // Update hidden position input
      const positionInput = field.querySelector("input[name*='[position]']")
      if (positionInput) {
        positionInput.value = position
      }

      // Update visible step number
      const numberElement = field.querySelector("[data-nested-fields-target='number']")
      if (numberElement) {
        numberElement.textContent = position
      }
    })
  }
}
