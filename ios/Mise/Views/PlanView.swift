import SwiftUI

/// A week of meals, a day at a time, and the shopping list that comes of it.
struct PlanView: View {
    @Environment(Session.self) private var session
    /// Any day of the week on show; the phone's own today to begin with.
    @State private var week = Day.today
    @State private var plan: Plan?
    @State private var error: String?
    @State private var adding: Plan.Day?
    @State private var building = false
    /// The week already opened at today, so coming back to it stays put.
    @State private var opened: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var mealTypeWidth = 74.0

    var body: some View {
        Group {
            if let plan {
                list(plan)
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle(plan.map { holdsToday($0) ? "This week" : Day.week($0.weekStarting) } ?? "Plan")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { week = Day.shifted(week, by: -7) } label: { Label("Previous week", systemImage: "chevron.left") }
                Button { week = Day.shifted(week, by: 7) } label: { Label("Next week", systemImage: "chevron.right") }
            }
            ToolbarItem(placement: .topBarLeading) {
                if let plan, !holdsToday(plan) {
                    Button("This week") { week = Day.today }
                }
            }
        }
        .task(id: week) { await load() }
        .sheet(item: $adding) { day in
            if let plan {
                AddMealView(plan: plan.id, day: day) { self.plan = $0 }
            }
        }
    }

    private func holdsToday(_ plan: Plan) -> Bool { plan.days.contains { $0.date == Day.today } }

    private func list(_ plan: Plan) -> some View {
        ScrollViewReader { proxy in
            days(plan)
                .onChange(of: plan.weekStarting, initial: true) {
                    guard opened != plan.weekStarting else { return }
                    opened = plan.weekStarting
                    // By Thursday the days that matter are off the bottom.
                    if holdsToday(plan) { proxy.scrollTo(Day.today, anchor: .top) }
                }
        }
    }

    private func days(_ plan: Plan) -> some View {
        List {
            ForEach(plan.days) { day in
                Section {
                    ForEach(day.meals) { meal in
                        mealRow(meal)
                            .swipeActions {
                                Button("Remove", role: .destructive) { Task { await remove(meal, from: plan) } }
                            }
                    }
                    ForEach(together(day), id: \.mealType) { meal in
                        NavigationLink(value: Route.cook(meal.recipes)) {
                            Label("Cook \(meal.mealType) together", systemImage: "flame").font(.subheadline)
                        }
                    }
                    Button { adding = day } label: {
                        Label("Add a meal", systemImage: "plus").font(.subheadline)
                    }
                } header: {
                    HStack {
                        Text(day.day).fontWeight(.semibold)
                        Text(Day.short(day.date)).fontWeight(.regular)
                        if day.date == Day.today { Chip(text: "Today", color: Theme.accent) }
                    }
                    .id(day.date)
                }
                .listRowBackground(Theme.surface)
            }

            Section {
                shopping(plan)
                if session.ai {
                    Button {
                        session.open(.chat(.mealPlan(plan.id)))
                    } label: {
                        Label("Ask the chefs about this week", systemImage: "bubble.left.and.bubble.right")
                    }
                }
            } footer: {
                if plan.shoppingList != nil {
                    Text("Updating keeps what's checked off and anything you added yourselves.")
                }
            }
            .listRowBackground(Theme.surface)
        }
        .kitchen()
        .refreshable { await load() }
        .problem(error)
    }

    /// The meals of a day with more than one recipe: an entree and its sides.
    private func together(_ day: Plan.Day) -> [(mealType: String, recipes: [Int])] {
        var order: [String] = []
        var recipes: [String: [Int]] = [:]
        for meal in day.meals {
            guard let id = meal.recipe?.id, recipes[meal.mealType]?.contains(id) != true else { continue }
            if recipes[meal.mealType] == nil { order.append(meal.mealType) }
            recipes[meal.mealType, default: []].append(id)
        }
        return order.compactMap { type in recipes[type].flatMap { $0.count > 1 ? (type, $0) : nil } }
    }

    @ViewBuilder
    private func mealRow(_ meal: Plan.Meal) -> some View {
        // Side by side, until the type is too large for two columns.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        let label = layout {
            Text(meal.mealType.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.muted)
                .frame(width: mealTypeWidth, alignment: .leading)
            Text(meal.title).foregroundStyle(meal.recipe == nil ? Theme.muted : Color.primary)
        }
        if let recipe = meal.recipe {
            NavigationLink(value: Route.recipe(recipe.id)) { label }
        } else {
            label
        }
    }

    @ViewBuilder
    private func shopping(_ plan: Plan) -> some View {
        if let list = plan.shoppingList {
            NavigationLink(value: Route.list(list.id)) {
                Label(list.unchecked == 0 ? "Shopping list: all in the cart" : "Shopping list: \(list.unchecked) of \(list.items) left", systemImage: "cart")
            }
        }
        if plan.hasRecipes {
            Button {
                Task { await build(plan) }
            } label: {
                BusyLabel(title: plan.shoppingList == nil ? "Make the shopping list" : "Update it from the plan",
                          systemImage: "wand.and.stars", busy: building)
            }
            .disabled(building)
        } else {
            Text("Plan a recipe or two and the shopping list writes itself.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: Work

    private func load() async {
        do {
            let loaded = try await session.call { try await $0.plan(week: week) }
            guard !Task.isCancelled else { return }
            plan = loaded
            error = nil
        } catch {
            if !Task.isCancelled, !error.isCancellation { self.error = error.localizedDescription }
        }
    }

    private func remove(_ meal: Plan.Meal, from plan: Plan) async {
        do {
            self.plan = try await session.call { try await $0.remove(meal: meal.id, from: plan.id) }
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func build(_ plan: Plan) async {
        building = true
        defer { building = false }
        do {
            let list = try await session.call { try await $0.shoppingList(for: plan.id) }
            session.listsDidChange()
            await load()
            session.open(.list(list.id))
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Pick what goes on a day: one of the household's recipes, or just a note
/// ("leftovers", "out with the Nguyens").
private struct AddMealView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let plan: Int
    let day: Plan.Day
    let added: (Plan) -> Void

    @State private var mealType = "dinner"
    @State private var search = ""
    @State private var note = ""
    @State private var recipes: [RecipeSummary]?
    @State private var error: String?
    @State private var saving = false
    @State private var searchError: String?
    @State private var attempt = 0

    private static let mealTypes = ["breakfast", "lunch", "dinner", "snack"]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Meal", selection: $mealType) {
                        ForEach(Self.mealTypes, id: \.self) { Text($0.titled).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    HStack {
                        TextField("Leftovers, eating out…", text: $note)
                        Button("Add") { Task { await add(recipe: nil) } }
                            .disabled(note.trimmingCharacters(in: .whitespaces).isEmpty || saving)
                    }
                } header: {
                    Text("Just a note")
                } footer: {
                    ErrorLine(text: error)
                }
                .listRowBackground(Theme.surface)

                Section("A recipe") {
                    if let searchError {
                        ErrorLine(text: searchError)
                        Button("Try again") { attempt += 1 }
                    } else if let recipes {
                        ForEach(recipes) { recipe in
                            Button { Task { await add(recipe: recipe.id) } } label: {
                                RecipeRow(recipe: recipe).foregroundStyle(Color.primary)
                            }
                            .disabled(saving)
                        }
                        if recipes.isEmpty {
                            Text(search.isEmpty ? "No recipes yet. Add some on the Recipes tab." : "Nothing by that name.")
                                .foregroundStyle(Theme.muted)
                        }
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .kitchen()
            .closesForLinks()
            .navigationTitle("\(day.day), \(Day.short(day.date))")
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
                    searchError = nil
                } catch {
                    if !error.isCancellation { searchError = error.localizedDescription }
                }
            }
        }
    }

    private func add(recipe: Int?) async {
        saving = true
        defer { saving = false }
        let trimmed = note.trimmingCharacters(in: .whitespaces)
        let meal = MiseClient.MealDraft(recipeId: recipe, date: day.date, mealType: mealType, notes: recipe == nil ? trimmed : nil)
        do {
            added(try await session.call { try await $0.add(meal, to: plan) })
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
