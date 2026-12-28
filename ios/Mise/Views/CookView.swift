import SwiftUI

/// Several recipes cooked at once: an entree and its sides. When to start
/// each for them to land together, the step each is on, and a timer a pot.
struct CookView: View {
    @Environment(Session.self) private var session
    @State private var ids: [Int]
    @State private var cook: Cook?
    @State private var error: String?
    @State private var adding = false
    /// Dishes showing every step, not only the one they are on.
    @State private var unfolded = Set<Int>()
    /// Dishes showing their ingredients.
    @State private var gathering = Set<Int>()

    private static let most = 6
    private static let presets = [1, 2, 3, 5, 10, 15, 20, 30, 45, 60]

    init(ids: [Int]) {
        _ids = State(initialValue: ids)
    }

    private var kitchen: Kitchen { session.kitchen }

    var body: some View {
        Group {
            if let cook {
                content(cook)
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle(ids.count > 1 ? "Cooking together" : "Cooking")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: ids) { await load() }
        .keepsScreenAwake()
        .sheet(isPresented: $adding) {
            DishPicker(taken: ids) { ids.append($0) }
        }
    }

    private func content(_ cook: Cook) -> some View {
        List {
            if cook.dishes.isEmpty {
                Section {
                    Text("Pick the dishes going on together: an entree and its sides, say.")
                        .foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.surface)
            }

            if cook.dishes.count > 1, cook.longestMinutes > 0 { timing(cook) }

            ForEach(Array(cook.dishes.enumerated()), id: \.element.id) { index, dish in
                dishSection(dish, color: Theme.dish(index))
            }

            Section {
                if ids.count < Self.most {
                    Button { adding = true } label: {
                        Label(cook.dishes.isEmpty ? "Pick a recipe" : "Add another dish", systemImage: "plus")
                    }
                }
                if !cook.dishes.isEmpty {
                    Button("Start over") { kitchen.startOver(ids) }
                }
            }
            .listRowBackground(Theme.surface)
        }
        .kitchen()
        .refreshable { await load() }
        .safeAreaInset(edge: .bottom, spacing: 0) { timers(cook) }
        .sensoryFeedback(.warning, trigger: kitchen.rings)
        .problem(error)
    }

    // MARK: Timing

    private func timing(_ cook: Cook) -> some View {
        let serveAt = kitchen.serveAt ?? Self.soonest(cook.longestMinutes)
        let untimed = cook.dishes.filter { $0.startAfterMinutes == nil }.map(\.recipe.title)
        return Section {
            DatePicker("Eat at", selection: Binding(get: { serveAt }, set: { kitchen.serveAt = $0 }), displayedComponents: .hourAndMinute)
            ForEach(cook.dishes.filter { $0.startAfterMinutes != nil }.sorted { ($0.startAfterMinutes ?? 0) < ($1.startAfterMinutes ?? 0) }) { dish in
                let after = dish.startAfterMinutes ?? 0
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(color(of: dish, in: cook)).frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dish.recipe.title).fontWeight(.semibold)
                        Text([Amount.minutes(dish.minutes), after == 0 ? "start first" : Amount.minutes(after).map { "\($0) later" }].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Text(serveAt.addingTimeInterval(TimeInterval(-dish.minutes * 60)).formatted(date: .omitted, time: .shortened))
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("When to start")
        } footer: {
            if !untimed.isEmpty {
                Text("No time written down for \(untimed.formatted(.list(type: .and))): fit \(untimed.count == 1 ? "it" : "them") in where you can.")
            }
        }
        .listRowBackground(Theme.surface)
    }

    /// As soon as the longest dish allows, to the next five minutes.
    private static func soonest(_ minutes: Int) -> Date {
        let step = 300.0
        let earliest = Date().addingTimeInterval(TimeInterval(minutes * 60)).timeIntervalSinceReferenceDate
        return Date(timeIntervalSinceReferenceDate: (earliest / step).rounded(.up) * step)
    }

    private func color(of dish: Cook.Dish, in cook: Cook) -> Color {
        Theme.dish(cook.dishes.firstIndex { $0.id == dish.id } ?? 0)
    }

    // MARK: A dish

    private func dishSection(_ dish: Cook.Dish, color: Color) -> some View {
        let recipe = dish.recipe
        let steps = recipe.steps
        let at = min(kitchen.steps[recipe.id] ?? 0, steps.count)
        let all = unfolded.contains(recipe.id)
        return Section {
            if !recipe.ingredients.isEmpty { ingredients(recipe, color: color) }

            if steps.isEmpty {
                Text("No steps written down for this one.").foregroundStyle(Theme.muted)
            } else {
                if all {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        stepRow(step, number: index + 1, recipe: recipe, current: index == at, color: color)
                            .contentShape(Rectangle())
                            .onTapGesture { kitchen.steps[recipe.id] = index }
                    }
                } else if at < steps.count {
                    stepRow(steps[at], number: at + 1, recipe: recipe, current: true, color: color)
                }
                if at == steps.count {
                    Label("Done. Keep it warm.", systemImage: "checkmark.circle.fill")
                        .labelStyle(ButtonLabelStyle())
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.herb)
                }
                HStack(spacing: 10) {
                    Button("Back") { kitchen.steps[recipe.id] = at - 1 }
                        .buttonStyle(.bordered)
                        .disabled(at == 0)
                    Button(all ? "Just this step" : "All steps") { unfolded.formSymmetricDifference([recipe.id]) }
                        .buttonStyle(.borderless)
                    Spacer()
                    Button(at >= steps.count - 1 ? "Finish" : "Next step") { kitchen.steps[recipe.id] = at + 1 }
                        .buttonStyle(.borderedProminent)
                        .disabled(at == steps.count)
                }
                .font(.subheadline)
            }
        } header: {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 10, height: 10)
                Text(recipe.title).fontWeight(.semibold)
                Spacer()
                if !steps.isEmpty {
                    Text(at == steps.count ? "Done" : "Step \(at + 1) of \(steps.count)").font(.caption).fixedSize()
                }
                Menu {
                    Menu {
                        ForEach(Self.presets, id: \.self) { minutes in
                            Button(Amount.minutes(minutes) ?? "") { kitchen.start(minutes: minutes, recipe: recipe.id, label: recipe.title) }
                        }
                    } label: {
                        Label("Set a timer", systemImage: "timer")
                    }
                    Button { session.open(.recipe(recipe.id)) } label: { Label("Open the recipe", systemImage: "book") }
                    Button(role: .destructive) { ids.removeAll { $0 == recipe.id } } label: {
                        Label("Take out of this cook", systemImage: "minus.circle")
                    }
                } label: {
                    Label("More for \(recipe.title)", systemImage: "ellipsis.circle").labelStyle(.iconOnly)
                }
            }
        }
        .listRowBackground(Theme.surface)
    }

    private func ingredients(_ recipe: Recipe, color: Color) -> some View {
        let done = kitchen.gathered[recipe.id] ?? []
        return DisclosureGroup(isExpanded: Binding(get: { gathering.contains(recipe.id) },
                                                   set: { if $0 { gathering.insert(recipe.id) } else { gathering.remove(recipe.id) } })) {
            ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { index, ingredient in
                Button {
                    kitchen.gathered[recipe.id, default: []].formSymmetricDifference([index])
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: done.contains(index) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(done.contains(index) ? Theme.herb : Theme.unchecked)
                        (Text(Amount.text(ingredient.quantity, ingredient.unit).map { "\($0) " } ?? "").fontWeight(.semibold)
                            + Text(ingredient.name)
                            + Text(ingredient.preparation.map { ", \($0)" } ?? "").foregroundStyle(Theme.muted)
                            + Text(ingredient.optional ? " (optional)" : "").foregroundStyle(Theme.muted))
                            .strikethrough(done.contains(index))
                            .opacity(done.contains(index) ? 0.5 : 1)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(done.contains(index) ? .isSelected : [])
            }
        } label: {
            Text("Ingredients").foregroundStyle(Color.primary)
                + Text("  \(done.count) of \(recipe.ingredients.count) gathered").font(.subheadline).foregroundStyle(Theme.muted)
        }
    }

    private func stepRow(_ step: Recipe.Step, number: Int, recipe: Recipe, current: Bool, color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(number))
                .font(.subheadline.weight(.bold))
                .frame(width: 28, height: 28)
                .background(current ? color : Theme.border.opacity(0.6), in: Circle())
                .foregroundStyle(current ? Color.white : Color.primary)
            VStack(alignment: .leading, spacing: 8) {
                Text(step.instruction)
                    .font(current ? .body : .subheadline)
                    .foregroundStyle(current ? Color.primary : Theme.muted)
                    .multilineTextAlignment(.leading)
                if let minutes = step.durationMinutes, minutes > 0, let time = Amount.minutes(minutes) {
                    Button {
                        kitchen.start(minutes: minutes, recipe: recipe.id, label: "\(recipe.title) · step \(number)")
                    } label: {
                        Label("Start \(time) timer", systemImage: "timer").labelStyle(ButtonLabelStyle())
                    }
                    .buttonStyle(.bordered)
                    .font(.subheadline)
                }
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(current ? .isSelected : [])
    }

    // MARK: Timers

    /// Every timer running, in sight wherever the list is scrolled to.
    @ViewBuilder
    private func timers(_ cook: Cook) -> some View {
        if !kitchen.timers.isEmpty {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 6) {
                    ForEach(kitchen.timers) { timer in
                        let left = Int(timer.endsAt.timeIntervalSince(context.date).rounded(.up))
                        let color = cook.dishes.firstIndex { $0.id == timer.recipe }.map(Theme.dish) ?? Theme.muted
                        HStack(spacing: 10) {
                            Circle().fill(left > 0 ? color : Color.white).frame(width: 10, height: 10)
                            Text(timer.label).font(.footnote).lineLimit(2)
                            Spacer()
                            Text(left > 0 ? Self.clock(left) : "Time!")
                                .font(.title3.weight(.semibold))
                                .monospacedDigit()
                            Button { kitchen.stop(timer) } label: {
                                Label("Stop the \(timer.label) timer", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                            }
                            .foregroundStyle(left > 0 ? Theme.muted : Color.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundStyle(left > 0 ? Color.primary : Color.white)
                        .background(left > 0 ? Theme.surface : Color.red, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(left > 0 ? Theme.border : Color.clear))
                        .accessibilityElement(children: .contain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.bar)
            }
        }
    }

    private static func clock(_ seconds: Int) -> String {
        let (hours, minutes, rest) = (seconds / 3600, seconds % 3600 / 60, seconds % 60)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }

    // MARK: Work

    private func load() async {
        do {
            let loaded = try await session.call { try await $0.cook(ids) }
            guard !Task.isCancelled else { return }
            cook = loaded
            error = nil
        } catch {
            if !Task.isCancelled, !error.isCancellation { self.error = error.localizedDescription }
        }
    }
}

/// One more recipe for the cook, from the household's.
private struct DishPicker: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let taken: [Int]
    let picked: (Int) -> Void

    @State private var search = ""
    @State private var recipes: [RecipeSummary]?
    @State private var error: String?
    @State private var attempt = 0

    var body: some View {
        NavigationStack {
            List {
                if let error {
                    ErrorLine(text: error)
                    Button("Try again") { attempt += 1 }
                } else if let recipes {
                    ForEach(recipes.filter { !taken.contains($0.id) }) { recipe in
                        Button {
                            picked(recipe.id)
                            dismiss()
                        } label: {
                            RecipeRow(recipe: recipe).foregroundStyle(Color.primary)
                        }
                    }
                    .listRowBackground(Theme.surface)
                    if recipes.allSatisfy({ taken.contains($0.id) }) {
                        Text(search.isEmpty ? "Nothing else to add." : "Nothing by that name.").foregroundStyle(Theme.muted)
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .kitchen()
            .closesForLinks()
            .navigationTitle("Add a dish")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search recipes")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .task(id: "\(attempt) \(search)") {
                if !search.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
                guard !Task.isCancelled else { return }
                do {
                    recipes = try await session.call { try await $0.recipes(search: search) }.recipes
                    error = nil
                } catch {
                    if !error.isCancellation { self.error = error.localizedDescription }
                }
            }
        }
    }
}
