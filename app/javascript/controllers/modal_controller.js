import { Controller } from "@hotwired/stimulus"

// Handles modal behavior (close on escape, click outside, etc.)
export default class extends Controller {
  connect() {
    // Close on escape key
    this.boundHandleKeydown = this.handleKeydown.bind(this)
    document.addEventListener("keydown", this.boundHandleKeydown)

    // Close on click outside
    this.boundHandleClickOutside = this.handleClickOutside.bind(this)
    this.element.parentElement?.addEventListener("click", this.boundHandleClickOutside)
  }

  disconnect() {
    document.removeEventListener("keydown", this.boundHandleKeydown)
    this.element.parentElement?.removeEventListener("click", this.boundHandleClickOutside)
  }

  handleKeydown(event) {
    if (event.key === "Escape") {
      this.close()
    }
  }

  handleClickOutside(event) {
    // If click was on the overlay (not the modal itself), close
    if (event.target.classList.contains("modal-overlay")) {
      this.close()
    }
  }

  close() {
    const overlay = this.element.closest(".modal-overlay")
    if (overlay) {
      overlay.remove()
      window.currentIngredientSelect?.focus()
    }
  }
}
