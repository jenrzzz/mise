import SwiftUI
import UIKit

/// One recipe, for cooking from: tick ingredients off as they are prepped,
/// tap the step you are on, and the screen stays awake.
struct RecipeView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let id: Int

    @State private var recipe: Recipe?
    @State private var error: String?
    @State private var prepped = Set<Int>()
    @State private var step: Int?
    @State private var instruction = ""
    @State private var refining = false
    @State private var planning = false
    @State private var notice: String?
    @State private var problem: String?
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
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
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
            HStack(spacing: 0) {
                fact("Prep", Amount.minutes(recipe.prepMinutes))
                fact("Cook", Amount.minutes(recipe.cookMinutes))
                fact("Total", Amount.minutes(recipe.totalMinutes))
                fact("Serves", String(recipe.servings))
            }
            .padding(.vertical, 10)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.border))
        }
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
            HStack(spacing: 10) {
                Button {
                    Task { await plan() }
                } label: {
                    BusyLabel(title: "Add to plan", systemImage: "calendar.badge.plus", busy: planning)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(planning)

                if session.ai {
                    Button {
                        session.open(.chat(.recipe(recipe.id)))
                    } label: {
                        Label("Ask the chefs", systemImage: "bubble.left.and.bubble.right").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            if let notice {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                    Text(notice)
                }
                .font(.footnote)
                .foregroundStyle(Theme.herb)
            }
            ErrorLine(text: problem)
        }
    }

    private func ingredientRow(_ ingredient: Recipe.Ingredient, done: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(done ? Theme.herb : Theme.border)
                (Text(Amount.text(ingredient.quantity, ingredient.unit).map { "\($0) " } ?? "").fontWeight(.semibold)
                    + Text(ingredient.name)
                    + Text(ingredient.preparation.map { ", \($0)" } ?? "").foregroundStyle(Theme.muted)
                    + Text(ingredient.optional ? " (optional)" : "").foregroundStyle(Theme.muted))
                    .strikethrough(done)
                    .opacity(done ? 0.5 : 1)
                    .multilineTextAlignment(.leading)
            }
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
                        Label(time, systemImage: "timer").font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
        .listRowBackground(current ? Theme.accent.opacity(0.1) : Theme.surface)
    }

    private var refine: some View {
        Section {
            HStack {
                TextField("What should be different?", text: $instruction, axis: .vertical)
                    .lineLimit(1...4)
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
            Text(refining ? "Rewriting the recipe. This can take a minute." : "“Make it dairy-free”, “double it”, “actually it was 2 tbsp of butter”.")
        }
        .listRowBackground(Theme.surface)
    }

    // MARK: Work

    private func load() async {
        do {
            recipe = try await session.call { try await $0.recipe(id) }
            error = nil
        } catch {
            self.error = error.localizedDescription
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
        defer { refining = false }
        do {
            let refined = try await session.call { try await $0.refine(recipe: id, asked) }
            recipe = refined.recipe
            notice = refined.summary
            problem = nil
            instruction = ""
            prepped = []
            session.recipesDidChange()
        } catch {
            problem = error.localizedDescription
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
