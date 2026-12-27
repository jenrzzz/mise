import { Controller } from "@hotwired/stimulus"

// Handles ingredient selection with "Add New" option
export default class extends Controller {
  static targets = ["select"]

  connect() {
    // Watch for changes to detect "Add New" selection
    this.selectTarget.addEventListener("change", this.handleChange.bind(this))

    // Listen for new ingredients being created
    this.boundHandleCreated = this.handleIngredientCreated.bind(this)
    document.addEventListener("ingredient:created", this.boundHandleCreated)
  }

  disconnect() {
    document.removeEventListener("ingredient:created", this.boundHandleCreated)
  }

  handleChange(event) {
    if (event.target.value === "new") {
      event.preventDefault()
      event.target.value = "" // Reset selection
      this.openModal()
    }
  }

  handleIngredientCreated(event) {
    const { id, name } = event.detail

    // Add the new option to this select (before the "Add new" option)
    const addNewOption = this.selectTarget.querySelector('option[value="new"]')
    const newOption = document.createElement("option")
    newOption.value = id
    newOption.textContent = name

    if (addNewOption) {
      this.selectTarget.insertBefore(newOption, addNewOption)
    } else {
      this.selectTarget.appendChild(newOption)
    }

    // If this select triggered the modal, select the new ingredient
    if (window.currentIngredientSelect === this.selectTarget) {
      this.selectTarget.value = id
      window.currentIngredientSelect = null
    }
  }

  openModal() {
    // Store reference to this select so we know which one to update
    window.currentIngredientSelect = this.selectTarget

    // Create and show modal
    this.showIngredientModal()
  }

  showIngredientModal() {
    // Remove existing modal if present
    const existing = document.getElementById("ingredient-modal")
    if (existing) existing.remove()

    // Create modal HTML
    const modal = document.createElement("div")
    modal.id = "ingredient-modal"
    modal.className = "modal-overlay"
    modal.innerHTML = `
      <div class="modal" data-controller="modal" role="dialog" aria-modal="true" aria-labelledby="ingredient-modal-title">
        <div class="modal-header">
          <h2 class="modal-title" id="ingredient-modal-title">Add New Ingredient</h2>
          <button type="button" class="btn btn-ghost btn-icon" data-action="click->modal#close" aria-label="Close">
            &times;
          </button>
        </div>
        <div id="ingredient-modal-messages"></div>
        <form action="/ingredients" method="post" data-turbo="true" class="modal-body">
          <input type="hidden" name="authenticity_token" value="${document.querySelector('meta[name="csrf-token"]').content}">

          <div class="form-group">
            <label class="form-label" for="ingredient_name">Name *</label>
            <input type="text" name="ingredient[name]" id="ingredient_name" class="form-input" required autofocus placeholder="e.g., Chicken breast">
          </div>

          <div class="form-group">
            <label class="form-label" for="ingredient_category">Category *</label>
            <select name="ingredient[category]" id="ingredient_category" class="form-select" required>
              <option value="">Select category...</option>
              <option value="produce">Produce</option>
              <option value="protein">Protein</option>
              <option value="dairy">Dairy</option>
              <option value="pantry">Pantry</option>
              <option value="frozen">Frozen</option>
              <option value="bakery">Bakery</option>
              <option value="beverages">Beverages</option>
              <option value="condiments">Condiments</option>
              <option value="spices">Spices</option>
              <option value="grains">Grains</option>
              <option value="canned">Canned</option>
              <option value="oils">Oils</option>
              <option value="other">Other</option>
            </select>
          </div>

          <div class="form-group">
            <label class="form-label" for="ingredient_default_unit">Default Unit</label>
            <input type="text" name="ingredient[default_unit]" id="ingredient_default_unit" class="form-input" placeholder="e.g., lb, oz, bunch">
          </div>

          <div class="form-group">
            <label class="form-hint" style="display: flex; align-items: center; gap: 0.5rem;">
              <input type="checkbox" name="ingredient[pantry_staple]" value="1" class="ingredient-checkbox">
              Pantry staple (usually on hand)
            </label>
          </div>

          <div class="modal-actions">
            <button type="button" class="btn btn-ghost" data-action="click->modal#close">Cancel</button>
            <button type="submit" class="btn btn-primary">Add Ingredient</button>
          </div>
        </form>
      </div>
    `

    document.body.appendChild(modal)

    // Focus the name input
    requestAnimationFrame(() => {
      document.getElementById("ingredient_name")?.focus()
    })
  }
}
