import SwiftUI

/// The household's recipes: searched, filtered, and added to by handing the
/// chefs a link or a pasted recipe.
struct RecipesView: View {
    @Environment(Session.self) private var session
    @State private var recipes: [RecipeSummary]?
    @State private var tags: [RecipeTag] = []
    @State private var nextPage: Int?
    @State private var captures: [Capture] = []
    @State private var search = ""
    @State private var tag: Int?
    @State private var quick = false
    @State private var error: String?
    @State private var capturing: CaptureDraft?
    @State private var showingSettings = false

    /// What the list is showing: a change in any of it starts a fresh load.
    private struct Query: Equatable {
        var search: String
        var tag: Int?
        var quick: Bool
        var changed: Int
    }

    private var query: Query {
        Query(search: search, tag: tag, quick: quick, changed: session.recipesChanged)
    }

    var body: some View {
        Group {
            if let recipes {
                list(recipes)
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle("Recipes")
        .searchable(text: $search, prompt: "Search recipes")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { showingSettings = true } label: { Label("Settings", systemImage: "gearshape") }
            }
            ToolbarItem(placement: .primaryAction) {
                Button { capturing = CaptureDraft() } label: { Label("Add a recipe", systemImage: "plus") }
            }
        }
        .sheet(item: $capturing) { draft in
            CaptureView(draft: draft) { await loadCaptures() }
        }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .task(id: query) {
            // Typing: wait for a pause before asking.
            if !search.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            await load()
        }
        .task(id: captures.contains(where: \.pending)) { await watchCaptures() }
    }

    private func list(_ recipes: [RecipeSummary]) -> some View {
        List {
            if !tags.isEmpty {
                filters
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            if !captures.isEmpty {
                Section("In the kitchen") {
                    ForEach(captures) { capture in
                        CaptureRow(capture: capture) { capturing = CaptureDraft(input: capture.input) }
                    }
                }
            }

            Section {
                ForEach(recipes) { recipe in
                    NavigationLink(value: Route.recipe(recipe.id)) { RecipeRow(recipe: recipe) }
                }
                if nextPage != nil {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .task { await loadMore() }
                }
            } footer: {
                ErrorLine(text: error)
            }
            .listRowBackground(Theme.surface)
        }
        .kitchen()
        .refreshable { await load() }
        .overlay {
            if recipes.isEmpty && captures.isEmpty { empty }
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "30 min or less", on: quick) { quick.toggle() }
                ForEach(tags) { candidate in
                    FilterChip(title: candidate.name, on: tag == candidate.id) {
                        tag = tag == candidate.id ? nil : candidate.id
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private var empty: some View {
        if search.isEmpty && tag == nil && !quick {
            ContentUnavailableView {
                Label("No recipes yet", systemImage: "book")
            } description: {
                Text("Paste a recipe, share a link, or just describe a dish. The chefs write it up.")
            } actions: {
                Button("Add a recipe") { capturing = CaptureDraft() }.buttonStyle(.borderedProminent)
            }
        } else {
            ContentUnavailableView.search
        }
    }

    // MARK: Loading

    private func load() async {
        do {
            async let page = session.call { try await $0.recipes(search: search, tag: tag, quick: quick) }
            async let captures = session.call { try await $0.captures() }
            let first = try await page
            recipes = first.recipes
            tags = first.tags
            nextPage = first.nextPage
            self.captures = (try? await captures) ?? []
            error = nil
        } catch is CancellationError {
        } catch let failure as URLError where failure.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let page = nextPage else { return }
        guard let more = try? await session.call({ try await $0.recipes(search: search, tag: tag, quick: quick, page: page) }) else { return }
        recipes = (recipes ?? []) + more.recipes
        nextPage = more.nextPage
    }

    private func loadCaptures() async {
        captures = (try? await session.call { try await $0.captures() }) ?? captures
    }

    /// While the chefs are working on something, look in on them; when one
    /// finishes, its recipe is in the list.
    private func watchCaptures() async {
        while captures.contains(where: \.pending) {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            let before = captures.filter(\.pending).count
            await loadCaptures()
            if captures.filter(\.pending).count < before { await load() }
        }
    }
}

struct RecipeRow: View {
    let recipe: RecipeSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(recipe.title).font(.headline)
            if let description = recipe.description, !description.isEmpty {
                Text(description).font(.subheadline).foregroundStyle(Theme.muted).lineLimit(2)
            }
            HStack(spacing: 6) {
                if let time = Amount.minutes(recipe.totalMinutes) {
                    HStack(spacing: 3) { Image(systemName: "clock"); Text(time) }
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                ForEach(recipe.tags.prefix(3), id: \.self) { Chip(text: $0) }
            }
        }
        .padding(.vertical, 3)
    }
}

/// Something the chefs are still reading, or couldn't make sense of.
private struct CaptureRow: View {
    let capture: Capture
    let retry: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if capture.pending {
                ProgressView()
            } else {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(capture.pending ? "Saffron's reading it…" : "That one didn't work")
                    .font(.subheadline.weight(.semibold))
                Text(capture.error ?? capture.input)
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(capture.pending ? 2 : 4)
                if !capture.pending {
                    Button("Try again", action: retry).font(.footnote.weight(.semibold))
                }
            }
        }
        .listRowBackground(Theme.surface)
    }
}
