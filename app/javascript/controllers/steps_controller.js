import { Controller } from "@hotwired/stimulus"

// Handles step navigation during cooking mode
// Click a step to make it the active/current step
export default class extends Controller {
  static targets = ["step"]

  connect() {
    // Ensure first step is active on load
    if (this.stepTargets.length > 0 && !this.hasActiveStep()) {
      this.stepTargets[0].classList.add("active")
    }
  }

  setActive(event) {
    const clickedStep = event.currentTarget

    // Remove active from all steps
    this.stepTargets.forEach(step => {
      step.classList.remove("active")
    })

    // Add active to clicked step
    clickedStep.classList.add("active")
  }

  hasActiveStep() {
    return this.stepTargets.some(step => step.classList.contains("active"))
  }

  // Navigate to next step (for future keyboard/swipe support)
  next() {
    const currentIndex = this.activeIndex()
    if (currentIndex < this.stepTargets.length - 1) {
      this.stepTargets[currentIndex].classList.remove("active")
      this.stepTargets[currentIndex + 1].classList.add("active")
    }
  }

  // Navigate to previous step
  previous() {
    const currentIndex = this.activeIndex()
    if (currentIndex > 0) {
      this.stepTargets[currentIndex].classList.remove("active")
      this.stepTargets[currentIndex - 1].classList.add("active")
    }
  }

  activeIndex() {
    return this.stepTargets.findIndex(step => step.classList.contains("active"))
  }
}
