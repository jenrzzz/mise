import SwiftUI

/// The conversations put away: open one to read, swipe to delete.
struct ChatArchivesView: View {
    @Environment(Session.self) private var session
    @State private var archives: [ChatArchives.Summary]?
    @State private var error: String?
    @State private var deleting: ChatArchives.Summary?

    var body: some View {
        Group {
            if let archives {
                List {
                    ForEach(archives) { archive in
                        NavigationLink(value: Route.chatArchive(archive.id)) { row(archive) }
                            .swipeActions {
                                // Not the destructive role: the row stays until it is confirmed.
                                Button("Delete", systemImage: "trash") { deleting = archive }.tint(.red)
                            }
                    }
                    .listRowBackground(Theme.surface)
                }
                .kitchen()
                .refreshable { await load() }
                .problem(error)
                .overlay {
                    if archives.isEmpty {
                        ContentUnavailableView("Nothing archived", systemImage: "archivebox",
                                               description: Text("Archive a conversation to start a fresh one and keep the old one here."))
                    }
                }
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle("Archived chats")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete this conversation?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { archive in
            Button("Delete", role: .destructive) { Task { await delete(archive.id) } }
        } message: { archive in
            Text("“\(archive.opening ?? archive.title)” is gone for everyone in the house and can't be brought back.")
        }
        .task { await load() }
    }

    private func row(_ archive: ChatArchives.Summary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(archive.opening ?? archive.title).font(.headline).lineLimit(2)
            Text("\(archive.title) · \(archive.messageCount) \(archive.messageCount == 1 ? "message" : "messages") · \(archive.archived)")
                .font(.caption)
                .foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 3)
    }

    private func load() async {
        do {
            archives = try await session.call { try await $0.chatArchives() }
            error = nil
        } catch {
            if !error.isCancellation { self.error = error.localizedDescription }
        }
    }

    private func delete(_ id: Int) async {
        do {
            try await session.call { try await $0.delete(chat: id) }
        } catch let failure as MiseClient.Failure where failure.status == 404 {
            // Already gone.
        } catch {
            self.error = error.localizedDescription
            return
        }
        withAnimation { archives?.removeAll { $0.id == id } }
        error = nil
    }
}

/// One of them, to read, pick back up or delete.
struct ChatArchiveView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let id: Int

    @State private var chat: Chat?
    @State private var error: String?
    @State private var deleting = false
    @State private var working = false

    var body: some View {
        Group {
            if let chat {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(chat.messages) { MessageView(message: $0) }
                    }
                    .padding(16)
                }
                .problem(error)
                .safeAreaInset(edge: .bottom) {
                    if chat.restorable {
                        Button { Task { await restore() } } label: {
                            BusyLabel(title: "Pick it back up", systemImage: "arrow.uturn.backward", busy: working)
                                .labelStyle(ButtonLabelStyle())
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(working)
                        .padding(12)
                        .background(.bar)
                    }
                }
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle(chat?.title ?? "Archived chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Delete", systemImage: "trash") { deleting = true }.disabled(chat == nil || working)
            }
        }
        .confirmationDialog("Delete this conversation?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await delete() } }
        } message: {
            Text("It's gone for everyone in the house and can't be brought back.")
        }
        .task { await load() }
    }

    private func load() async {
        do {
            chat = try await session.call { try await $0.chatArchive(id) }
            error = nil
        } catch {
            if !error.isCancellation { self.error = error.localizedDescription }
        }
    }

    private func restore() async {
        working = true
        defer { working = false }
        do {
            let chat = try await session.call { try await $0.restore(chat: id) }
            session.resume(chat.context)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func delete() async {
        working = true
        defer { working = false }
        do {
            try await session.call { try await $0.delete(chat: id) }
        } catch let failure as MiseClient.Failure where failure.status == 404 {
            // Already gone.
        } catch {
            self.error = error.localizedDescription
            return
        }
        dismiss()
    }
}
