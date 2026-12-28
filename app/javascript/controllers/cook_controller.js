import { Controller } from "@hotwired/stimulus"

// Cooking several recipes at once (cooks/show): which step each dish is on,
// what has been gathered, and a timer per pot. All of it lives in this
// browser, so a reload (or adding a dish) picks up where the cook left off.
const STORE = "mise:cook"
const STALE = 12 * 60 * 60 * 1000 // yesterday's dinner is not tonight's
const RING_FOR = 2 * 60 * 1000

export default class extends Controller {
  static targets = ["dish", "ingredient", "gathered", "timers", "serveAt", "startAt"]

  connect() {
    this.state = this.read()
    this.dishTargets.forEach(dish => this.showDish(dish))
    this.ingredientTargets.forEach(box => { box.checked = this.place(box.dataset.recipe).gathered.includes(Number(box.dataset.index)) })
    this.showGathered()
    this.showSchedule()
    this.showTimers()
    this.ticking = setInterval(() => this.showTimers(), 500)
    this.wake = () => { if (document.visibilityState === "visible") this.stayAwake() }
    document.addEventListener("visibilitychange", this.wake)
    this.stayAwake()
  }

  disconnect() {
    clearInterval(this.ticking)
    document.removeEventListener("visibilitychange", this.wake)
    this.lock?.release().catch(() => {})
    document.title = document.title.replace(/^⏰ /, "")
  }

  // --- Steps ----------------------------------------------------------------

  next(event) { this.move(event, +1) }
  back(event) { this.move(event, -1) }

  goTo(event) {
    const dish = event.target.closest("[data-cook-target='dish']")
    this.setStep(dish, this.steps(dish).indexOf(event.target.closest("[data-role='step']")))
  }

  move(event, by) {
    const dish = event.target.closest("[data-cook-target='dish']")
    this.setStep(dish, this.place(dish.dataset.recipe).step + by)
  }

  setStep(dish, step) {
    this.place(dish.dataset.recipe).step = Math.max(0, Math.min(step, this.steps(dish).length))
    this.write()
    this.showDish(dish)
  }

  toggleAll(event) {
    const dish = event.target.closest("[data-cook-target='dish']")
    const all = dish.classList.toggle("cook-dish-all")
    event.target.setAttribute("aria-expanded", all)
    event.target.textContent = all ? "Just this step" : "All steps"
  }

  startOver() {
    this.dishTargets.forEach(dish => {
      delete this.state.dishes[dish.dataset.recipe]
      this.showDish(dish)
    })
    this.ingredientTargets.forEach(box => { box.checked = false })
    this.write()
    this.showGathered()
  }

  steps(dish) {
    return [...dish.querySelectorAll("[data-role='step']")]
  }

  // One past the last step is "done".
  showDish(dish) {
    const steps = this.steps(dish)
    if (steps.length === 0) return
    const at = Math.min(this.place(dish.dataset.recipe).step, steps.length)
    const done = at === steps.length

    steps.forEach((step, index) => {
      step.classList.toggle("active", index === at)
      const number = step.querySelector(".step-number")
      if (index === at) number.setAttribute("aria-current", "step")
      else number.removeAttribute("aria-current")
    })
    dish.classList.toggle("cook-dish-done", done)
    dish.querySelector("[data-role='progress']").textContent =
      done ? `All ${steps.length} steps done` : `Step ${at + 1} of ${steps.length}`
    dish.querySelector("[data-role='finished']").hidden = !done
    dish.querySelector("[data-role='back']").disabled = at === 0
    const next = dish.querySelector("[data-role='next']")
    next.disabled = done
    next.textContent = at >= steps.length - 1 ? "Finish" : "Next step"
  }

  // --- Ingredients ----------------------------------------------------------

  gather(event) {
    const box = event.target
    const place = this.place(box.dataset.recipe)
    const index = Number(box.dataset.index)
    place.gathered = place.gathered.filter(other => other !== index)
    if (box.checked) place.gathered.push(index)
    this.write()
    this.showGathered()
  }

  showGathered() {
    if (!this.hasGatheredTarget) return
    const boxes = this.ingredientTargets
    this.gatheredTarget.textContent = `${boxes.filter(box => box.checked).length} of ${boxes.length} gathered`
  }

  // --- When to start what ---------------------------------------------------

  setServeAt() {
    this.state.serveAt = this.serveAtTarget.value ? { time: this.serveAtTarget.value, at: Date.now() } : null
    this.write()
    this.showSchedule()
  }

  // With no time chosen: as soon as the longest dish allows, to the next five minutes.
  showSchedule() {
    if (!this.hasServeAtTarget) return
    const longest = Math.max(...this.startAtTargets.map(element => Number(element.dataset.minutes)))
    let time = this.state.serveAt?.time
    if (!time) {
      const soonest = new Date(Math.ceil((Date.now() + longest * 60000) / 300000) * 300000)
      time = `${String(soonest.getHours()).padStart(2, "0")}:${String(soonest.getMinutes()).padStart(2, "0")}`
    }
    this.serveAtTarget.value = time
    const [ hours, minutes ] = time.split(":").map(Number)
    this.startAtTargets.forEach(element => {
      const start = new Date()
      start.setHours(hours, minutes - Number(element.dataset.minutes), 0, 0)
      element.textContent = `· ${start.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" })}`
    })
  }

  // --- Timers ---------------------------------------------------------------

  startTimer(event) {
    const button = event.currentTarget
    const dish = button.closest("[data-cook-target='dish']")
    this.addTimer(dish, Number(button.dataset.minutes), `${dish.dataset.title} · step ${button.dataset.step}`)
  }

  startOwnTimer(event) {
    event.preventDefault()
    const dish = event.target.closest("[data-cook-target='dish']")
    const input = dish.querySelector("[data-role='minutes']")
    const minutes = Math.floor(Number(input.value))
    if (!(minutes > 0)) return input.focus()
    this.addTimer(dish, minutes, dish.dataset.title)
    input.value = ""
  }

  addTimer(dish, minutes, label) {
    this.sound() // while there is a tap to allow it
    this.state.timers.push({ id: `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`, recipe: dish.dataset.recipe, label, endsAt: Date.now() + minutes * 60000 })
    this.write()
    this.showTimers()
  }

  stopTimer(event) {
    const id = event.currentTarget.dataset.timer
    this.state.timers = this.state.timers.filter(timer => timer.id !== id)
    this.write()
    this.showTimers()
  }

  showTimers() {
    const timers = [...this.state.timers].sort((a, b) => a.endsAt - b.endsAt)
    const now = Date.now()
    const tray = this.timersTarget
    tray.hidden = timers.length === 0

    // One row a timer, kept between ticks so a button can be pressed.
    const rows = new Map([...tray.children].map(row => [ row.dataset.timer, row ]))
    timers.forEach((timer, index) => {
      const row = rows.get(timer.id) || this.timerRow(timer)
      rows.delete(timer.id)
      if (tray.children[index] !== row) tray.insertBefore(row, tray.children[index] || null)
      const left = Math.max(0, Math.ceil((timer.endsAt - now) / 1000))
      row.querySelector(".cook-timer-time").textContent = left > 0 ? this.clock(left) : "Time!"
      row.classList.toggle("cook-timer-ringing", left === 0)
    })
    rows.forEach(row => row.remove())

    const ringing = timers.filter(timer => timer.endsAt <= now)
    document.title = (ringing.length ? "⏰ " : "") + document.title.replace(/^⏰ /, "")
    // Every few seconds until it is stopped, or nobody has come for it.
    if (ringing.some(timer => now - timer.endsAt < RING_FOR) && now - (this.rang || 0) > 4000) {
      this.rang = now
      this.ring()
    }
  }

  timerRow(timer) {
    const row = document.createElement("div")
    row.className = "cook-timer"
    row.dataset.timer = timer.id
    const dish = this.dishTargets.find(dish => dish.dataset.recipe === timer.recipe)
    if (dish) row.style.setProperty("--dish", dish.style.getPropertyValue("--dish"))

    const dot = document.createElement("span")
    dot.className = "cook-dot"
    dot.setAttribute("aria-hidden", "true")
    const label = document.createElement("span")
    label.className = "cook-timer-label"
    label.textContent = timer.label
    const time = document.createElement("span")
    time.className = "cook-timer-time"
    const stop = document.createElement("button")
    stop.type = "button"
    stop.className = "remove-button"
    stop.textContent = "×"
    stop.setAttribute("aria-label", `Stop the ${timer.label} timer`)
    stop.dataset.timer = timer.id
    stop.addEventListener("click", event => this.stopTimer(event))

    row.append(dot, label, time, stop)
    return row
  }

  clock(seconds) {
    const hours = Math.floor(seconds / 3600)
    const minutes = Math.floor((seconds % 3600) / 60)
    const rest = String(seconds % 60).padStart(2, "0")
    return hours > 0 ? `${hours}:${String(minutes).padStart(2, "0")}:${rest}` : `${minutes}:${rest}`
  }

  sound() {
    try {
      this.audio ||= new (window.AudioContext || window.webkitAudioContext)()
      if (this.audio.state === "suspended") this.audio.resume()
    } catch {
      this.audio = null
    }
    return this.audio
  }

  // Three pips, and a buzz where there is one.
  ring() {
    navigator.vibrate?.([ 200, 100, 200, 100, 200 ])
    const audio = this.sound()
    if (!audio) return
    for (let pip = 0; pip < 3; pip++) {
      const at = audio.currentTime + pip * 0.3
      const tone = audio.createOscillator()
      const volume = audio.createGain()
      tone.frequency.value = 880
      volume.gain.setValueAtTime(0.0001, at)
      volume.gain.exponentialRampToValueAtTime(0.4, at + 0.02)
      volume.gain.exponentialRampToValueAtTime(0.0001, at + 0.2)
      tone.connect(volume).connect(audio.destination)
      tone.start(at)
      tone.stop(at + 0.22)
    }
  }

  // --- Keeping its place ----------------------------------------------------

  // The screen stays on while there is cooking going on, where the browser can.
  async stayAwake() {
    try {
      this.lock = await navigator.wakeLock?.request("screen")
    } catch {
      // Low battery, or not allowed: the page works the same.
    }
  }

  place(recipe) {
    const place = (this.state.dishes[recipe] ||= { step: 0, gathered: [] })
    place.at = Date.now()
    return place
  }

  read() {
    let saved = {}
    try {
      saved = JSON.parse(localStorage.getItem(STORE)) || {}
    } catch {
      // Unreadable, or no storage: start clean.
    }
    const fresh = Date.now() - STALE
    const dishes = Object.fromEntries(Object.entries(saved.dishes || {}).filter(([ , place ]) => place.at > fresh))
    return {
      dishes,
      timers: (saved.timers || []).filter(timer => timer.endsAt > fresh),
      serveAt: saved.serveAt?.at > fresh ? saved.serveAt : null
    }
  }

  write() {
    try {
      localStorage.setItem(STORE, JSON.stringify(this.state))
    } catch {
      // Private browsing: it still works until the page is left.
    }
  }
}
