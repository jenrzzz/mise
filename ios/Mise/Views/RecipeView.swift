import SwiftUI
import UIKit

/// One recipe, for cooking from: tick ingredients off as they are prepped,
/// tap the step you are on, and the screen stays awake.
struct RecipeView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let id: Int

    @State private var recipe: Recipe?
    @State private var error: String?
    @State private var prepped = Set<Int>()
    @State private var step: Int?
    @State private var instruction = ""
    @State private var refining = false
    @FocusState private var refineFocused: Bool
    @State private var planning = false
    @State private var notice: String?
    @State private var problem: String?
    /// What came of refining, said beside the box it was asked in.
    @State private var refined: String?
    @State private var refineProblem: String?
    @State private var confirmingDelete = false

    var body: some View {
        Group {
            if let recipe {
                content(recipe)
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .keepsScreenAwake()
    }

    private func content(_ recipe: Recipe) -> some View {
        List {
            Section {
                header(recipe)
                actions(recipe)
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if !recipe.ingredients.isEmpty {
                Section {
                    ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { index, ingredient in
                        ingredientRow(ingredient, done: prepped.contains(index)) {
                            prepped.formSymmetricDifference([index])
                        }
                    }
                } header: {
                    HStack {
                        Text("Ingredients")
                        Spacer()
                        if !prepped.isEmpty { Button("Clear") { prepped = [] }.font(.footnote) }
                    }
                }
                .listRowBackground(Theme.surface)
            }

            if !recipe.steps.isEmpty {
                Section("Instructions") {
                    ForEach(recipe.steps, id: \.position) { item in
                        stepRow(item, current: step == item.position)
                    }
                    NavigationLink(value: Route.cook([recipe.id])) {
                        Label("Cook with other recipes", systemImage: "flame")
                    }
                }
                .listRowBackground(Theme.surface)
            }

            if session.ai { refine }

            if recipe.sourceUrl?.isEmpty == false || recipe.sourceNotes?.isEmpty == false {
                Section("Source") {
                    if let source = recipe.sourceUrl, let url = URL(string: source), url.scheme?.hasPrefix("http") == true {
                        Link(url.host ?? source, destination: url)
                    }
                    if let notes = recipe.sourceNotes, !notes.isEmpty {
                        Text(notes).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                }
                .listRowBackground(Theme.surface)
            }
        }
        .kitchen()
        .scrollDismissesKeyboard(.interactively)
        .contentMargins(.top, 0, for: .scrollContent)
        .refreshable { await load() }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(role: .destructive) { confirmingDelete = true } label: { Label("Delete recipe", systemImage: "trash") }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog("Delete \(recipe.title)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await delete() } }
        } message: {
            Text("It comes off any week it was planned for.")
        }
    }

    private func header(_ recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(recipe.title).font(.system(.title, design: .serif, weight: .bold))
            if let description = recipe.description, !description.isEmpty {
                Text(description).foregroundStyle(Theme.muted)
            }
            if !recipe.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) { ForEach(recipe.tags, id: \.self) { Chip(text: $0, color: Theme.herb) } }
                }
            }
            // A row, or two columns when the type is too large for one.
            Group {
                if typeSize.isAccessibilitySize {
                    LazyVGrid(columns: [GridItem(), GridItem()], spacing: 12) { facts(recipe) }
                } else {
                    HStack(spacing: 0) { facts(recipe) }
                }
            }
            .padding(.vertical, 10)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.border))
        }
    }

    @ViewBuilder
    private func facts(_ recipe: Recipe) -> some View {
        fact("Prep", Amount.minutes(recipe.prepMinutes))
        fact("Cook", Amount.minutes(recipe.cookMinutes))
        fact("Total", Amount.minutes(recipe.totalMinutes))
        fact("Serves", String(recipe.servings))
    }

    @ViewBuilder
    private func fact(_ label: String, _ value: String?) -> some View {
        if let value {
            VStack(spacing: 2) {
                Text(label.uppercased()).font(.caption2).foregroundStyle(Theme.muted)
                Text(value).font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        }
    }

    private func actions(_ recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Side by side while they fit; one above the other in large type.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actionButtons(recipe) }
                VStack(spacing: 10) { actionButtons(recipe) }
            }
            .labelStyle(ButtonLabelStyle())
            if let notice {
                DoneLine(text: notice)
            }
            ErrorLine(text: problem)
        }
    }

    @ViewBuilder
    private func actionButtons(_ recipe: Recipe) -> some View {
        Button {
            Task { await plan() }
        } label: {
            BusyLabel(title: "Add to plan", systemImage: "calendar.badge.plus", busy: planning)
                .lineLimit(1).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(planning)

        if session.ai {
            Button {
                session.open(.chat(.recipe(recipe.id)))
            } label: {
                Label("Ask the chefs", systemImage: "bubble.left.and.bubble.right").lineLimit(1).frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    private func ingredientRow(_ ingredient: Recipe.Ingredient, done: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(done ? Theme.herb : Theme.unchecked)
                (Text(Amount.text(ingredient.quantity, ingredient.unit).map { "\($0) " } ?? "").fontWeight(.semibold)
                    + Text(ingredient.name)
                    + Text(ingredient.preparation.map { ", \($0)" } ?? "").foregroundStyle(Theme.muted)
                    + Text(ingredient.optional ? " (optional)" : "").foregroundStyle(Theme.muted))
                    .strikethrough(done)
                    .opacity(done ? 0.5 : 1)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(done ? .isSelected : [])
    }

    private func stepRow(_ item: Recipe.Step, current: Bool) -> some View {
        Button {
            step = current ? nil : item.position
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Text(String(item.position))
                    .font(.subheadline.weight(.bold))
                    .frame(width: 28, height: 28)
                    .background(current ? Theme.accent : Theme.border.opacity(0.6), in: Circle())
                    .foregroundStyle(current ? Color.white : Color.primary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.instruction).multilineTextAlignment(.leading)
                    if let time = Amount.minutes(item.durationMinutes) {
                        Label(time, systemImage: "timer").labelStyle(ButtonLabelStyle()).font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(current ? .isSelected : [])
        .listRowBackground(current ? Theme.accent.opacity(0.1) : Theme.surface)
    }

    private var refine: some View {
        Section {
            HStack {
                TextField("What should be different?", text: $instruction, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($refineFocused)
                    .disabled(refining)
                    .onSubmit { Task { await refineIt() } }
                if refining {
                    ProgressView()
                } else {
                    Button("Refine") { Task { await refineIt() } }
                        .disabled(instruction.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        } header: {
            Text("Refine")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if let refined, !refining { DoneLine(text: refined) }
                ErrorLine(text: refineProblem)
                Text(refining ? "Rewriting the recipe. This can take a minute." : "“Make it dairy-free”, “double it”, “actually it was 2 tbsp of butter”.")
            }
        }
        .listRowBackground(Theme.surface)
    }

    // MARK: Work

    private func load() async {
        do {
            recipe = try await session.call { try await $0.recipe(id) }
            error = nil
        } catch {
            if !error.isCancellation { self.error = error.localizedDescription }
        }
    }

    private func plan() async {
        planning = true
        defer { planning = false }
        do {
            let planned = try await session.call { try await $0.plan(recipe: id) }
            notice = "Planned for dinner \(planned.day == "today" ? "today" : "on \(planned.day)")."
            problem = nil
        } catch {
            problem = error.localizedDescription
        }
    }

    private func refineIt() async {
        let asked = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !asked.isEmpty, !refining else { return }
        refining = true
        // The answer comes in under the box, where the keyboard is.
        refineFocused = false
        refineProblem = nil
        defer { refining = false }
        do {
            let answer = try await session.call { try await $0.refine(recipe: id, asked) }
            recipe = answer.recipe
            refined = answer.summary
            instruction = ""
            prepped = []
            session.recipesDidChange()
        } catch {
            refineProblem = error.localizedDescription
        }
    }

    private func delete() async {
        do {
            try await session.call { try await $0.delete(recipe: id) }
            session.recipesDidChange()
            dismiss()
        } catch {
            problem = error.localizedDescription
        }
    }
}
