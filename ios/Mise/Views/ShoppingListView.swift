import SwiftUI

/// One list, for the store: by section, a tap to check off, and what
/// someone else checks off turns up on its own.
struct ShoppingListView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let id: Int

    @State private var list: ShoppingList?
    @State private var error: String?
    /// Taps mise hasn't answered yet: shown as tapped whatever an older answer says.
    @State private var pending: [Int: Bool] = [:]
    @State private var newItem = ""
    @State private var adding = false
    @FocusState private var addFocused: Bool

    var body: some View {
        Group {
            if let list {
                content(list)
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle(list?.name ?? "Shopping list")
        .navigationBarTitleDisplayMode(.inline)
        // In the store the list gets the whole screen, and the add bar the bottom of it.
        .toolbar(.hidden, for: .tabBar)
        .task { await watch() }
    }

    private func checked(_ item: ShoppingList.Item) -> Bool {
        pending[item.id] ?? item.checked
    }

    private func content(_ list: ShoppingList) -> some View {
        let left = list.items.filter { !checked($0) }.count
        return List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(list.items.count - left), total: Double(max(list.items.count, 1)))
                        .tint(Theme.herb)
                    Text(list.items.isEmpty ? "Nothing on the list yet" : left == 0 ? "Everything's in the cart" : "\(left) of \(list.items.count) left")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            ForEach(sections(of: list), id: \.name) { section in
                Section(section.name.titled) {
                    ForEach(section.items) { item in
                        row(item)
                            .swipeActions {
                                Button("Delete", role: .destructive) { Task { await change { try await $0.remove(item: item.id, from: id) } } }
                            }
                    }
                }
                .listRowBackground(Theme.surface)
            }
        }
        .kitchen()
        .refreshable { await load() }
        .contentMargins(.top, 0, for: .scrollContent)
        .safeAreaInset(edge: .bottom) { addBar }
        .problem(error)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if list.completed {
                    Button("Reopen") { Task { await finish("active") } }
                } else {
                    Button("Finish") { Task { await finish("completed") } }.bold()
                }
            }
        }
    }

    private func row(_ item: ShoppingList.Item) -> some View {
        let done = checked(item)
        return Button {
            Task { await toggle(item) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(done ? Theme.herb : Theme.unchecked)
                VStack(alignment: .leading, spacing: 2) {
                    (Text(Amount.text(item.quantity, item.unit).map { "\($0) " } ?? "").fontWeight(.semibold) + Text(item.name))
                        .strikethrough(done)
                    if let notes = item.notes, !notes.isEmpty {
                        Text(notes).font(.caption).foregroundStyle(Theme.muted).lineLimit(2)
                    }
                }
                .opacity(done ? 0.45 : 1)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(done ? .isSelected : [])
    }

    private var addBar: some View {
        HStack(spacing: 10) {
            TextField("Add an item", text: $newItem)
                .focused($addFocused)
                .submitLabel(.done)
                .onSubmit { Task { await add() } }
            if adding {
                ProgressView()
            } else if !newItem.trimmingCharacters(in: .whitespaces).isEmpty {
                Button { Task { await add() } } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                    .accessibilityLabel("Add")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private struct ListSection {
        let name: String
        let items: [ShoppingList.Item]
    }

    /// In the order the store goes, a section mise doesn't know last.
    private func sections(of list: ShoppingList) -> [ListSection] {
        let grouped = Dictionary(grouping: list.items, by: \.section)
        let known = list.sections.filter { grouped[$0] != nil }
        let others = grouped.keys.filter { !list.sections.contains($0) }.sorted()
        return (known + others).map { ListSection(name: $0, items: grouped[$0] ?? []) }
    }

    // MARK: Work

    private func load() async {
        do {
            let loaded = try await session.call { try await $0.shoppingList(id) }
            guard !Task.isCancelled else { return }
            list = loaded
            error = nil
        } catch {
            if !Task.isCancelled, !error.isCancellation, list == nil { self.error = error.localizedDescription }
        }
    }

    /// While the list is on screen, pick up what the other shopper checked off.
    private func watch() async {
        await load()
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled, pending.isEmpty { await load() }
        }
    }

    private func toggle(_ item: ShoppingList.Item) async {
        let want = !checked(item)
        pending[item.id] = want
        await change { try await $0.set(item: item.id, in: id, checked: want) }
        if pending[item.id] == want { pending[item.id] = nil }
    }

    private func add() async {
        let name = newItem.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !adding else { return }
        adding = true
        defer { adding = false }
        if await change({ try await $0.add(item: name, to: id) }) {
            newItem = ""
            addFocused = true
        }
    }

    private func finish(_ status: String) async {
        if await change({ try await $0.set(list: id, status: status) }) {
            session.listsDidChange()
            if status == "completed" { dismiss() }
        }
    }

    /// Each change answers with the whole list as it now stands.
    @discardableResult
    private func change(_ work: (MiseClient) async throws -> ShoppingList) async -> Bool {
        do {
            list = try await session.call(work)
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }
}
