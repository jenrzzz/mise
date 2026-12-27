import SwiftUI

/// The household's shopping lists: the ones still being shopped, then the done.
struct ShoppingListsView: View {
    @Environment(Session.self) private var session
    @State private var lists: ShoppingLists?
    @State private var error: String?

    var body: some View {
        Group {
            if let lists {
                List {
                    section("To shop", lists.inProgress)
                    section("Done", lists.completed)
                }
                .kitchen()
                .refreshable { await load() }
                .problem(error)
                .overlay {
                    if lists.inProgress.isEmpty && lists.completed.isEmpty {
                        ContentUnavailableView {
                            Label("No shopping lists yet", systemImage: "cart")
                        } description: {
                            Text("Plan a few meals, then make the week's list from the plan.")
                        } actions: {
                            Button("Go to the plan") { session.tab = .plan }.buttonStyle(.borderedProminent)
                        }
                    }
                }
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle("Shop")
        // Again each time the tab comes back: a list may have been checked off inside.
        .task(id: session.listsChanged) { await load() }
    }

    @ViewBuilder
    private func section(_ title: String, _ lists: [ShoppingLists.Summary]) -> some View {
        if !lists.isEmpty {
            Section(title) {
                ForEach(lists) { list in
                    NavigationLink(value: Route.list(list.id)) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(list.name).font(.headline)
                            ProgressView(value: Double(list.count - list.unchecked), total: Double(max(list.count, 1)))
                                .tint(Theme.herb)
                            Text(list.count == 0 ? "Nothing on it yet" : list.unchecked == 0 ? "All \(list.count) in the cart" : "\(list.unchecked) of \(list.count) left")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
            .listRowBackground(Theme.surface)
        }
    }

    private func load() async {
        do {
            lists = try await session.call { try await $0.shoppingLists() }
            error = nil
        } catch {
            if !error.isCancellation { self.error = error.localizedDescription }
        }
    }
}
