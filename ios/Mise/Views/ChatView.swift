import SwiftUI

/// A conversation with Saffron and Maggie: the kitchen's own, or the one
/// about a recipe or a week. They can search recipes, plan meals and add to
/// the shopping list as they talk.
struct ChatView: View {
    @Environment(Session.self) private var session
    let context: ChatContext

    @State private var chat: Chat?
    @State private var error: String?
    @State private var text = ""
    @State private var sending = false
    @State private var clearing = false
    @FocusState private var focused: Bool

    private static let bottom = "bottom"

    var body: some View {
        Group {
            if let chat {
                conversation(chat)
            } else {
                Waiting(error: error) { await load() }
            }
        }
        .background(Theme.background)
        .navigationTitle(context == .freeform ? "Saffron & Maggie" : chat?.title ?? "Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { menu } }
        .confirmationDialog("Clear this conversation?", isPresented: $clearing, titleVisibility: .visible) {
            Button("Clear", role: .destructive) { Task { await putAway { try await $0.delete(chat: $1) } } }
        } message: {
            Text("It's deleted for everyone in the house and can't be brought back. Archive it to keep it.")
        }
        .task { await load() }
        .task(id: chat?.replying) { await listen() }
    }

    private var menu: some View {
        Menu {
            Group {
                Button("Archive and start fresh", systemImage: "archivebox") {
                    Task { await putAway { try await $0.archive(chat: $1) } }
                }
                Button("Clear conversation…", systemImage: "trash", role: .destructive) { clearing = true }
            }
            .disabled(chat?.messages.isEmpty != false || sending)
            Divider()
            Button("Archived chats", systemImage: "tray.full") { session.open(.chatArchives) }
        } label: {
            Label("Conversation", systemImage: "ellipsis.circle")
        }
    }

    private func conversation(_ chat: Chat) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if chat.messages.isEmpty { intro }
                    ForEach(chat.messages) { MessageView(message: $0) }
                    if chat.replying { MessageView.writing(chat.draft) }
                    ErrorLine(text: error)
                    Color.clear.frame(height: 1).id(Self.bottom)
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .defaultScrollAnchor(.bottom)
            .onChange(of: chat.messages.count) { withAnimation { proxy.scrollTo(Self.bottom) } }
            .onChange(of: chat.draft) { proxy.scrollTo(Self.bottom) }
            .onChange(of: chat.replying) { withAnimation { proxy.scrollTo(Self.bottom) } }
        }
        .safeAreaInset(edge: .bottom) {
            if session.ai {
                composer(chat)
            } else {
                Text("The chefs are out: the server has no AI key yet.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(.bar)
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(session.me?.companions ?? []) { companion in
                HStack(alignment: .top, spacing: 10) {
                    Text(companion.emoji).font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(companion.name).font(.headline)
                        Text(companion.tagline).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                }
            }
            Text("They can search your recipes, plan your week, and add to your shopping list. Just ask.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.border))
    }

    private func composer(_ chat: Chat) -> some View {
        VStack(spacing: 8) {
            if !chat.replying && text.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(chat.prompts, id: \.self) { prompt in
                            FilterChip(title: prompt, on: false) { Task { await say(prompt) } }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Ask the chefs…", text: $text, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($focused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.border))
                Button {
                    Task { await say(text) }
                } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                }
                .accessibilityLabel("Send")
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sending || chat.replying)
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: Work

    private func load() async {
        do {
            let loaded = try await session.call { try await $0.chat(context) }
            guard !Task.isCancelled else { return }
            chat = loaded
            error = nil
        } catch {
            if !Task.isCancelled, !error.isCancellation { self.error = error.localizedDescription }
        }
    }

    /// While they are writing, ask how far they have got.
    private func listen() async {
        guard chat?.replying == true else { return }
        while chat?.replying == true, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled else { return }
            await load()
        }
        // What they did while talking may show on the other tabs.
        if chat?.messages.last?.role == "assistant" {
            session.recipesDidChange()
            session.listsDidChange()
        }
    }

    /// Archive or clear the conversation on screen, and show the new one.
    private func putAway(_ work: (MiseClient, Int) async throws -> Void) async {
        guard let id = chat?.id, !sending else { return }
        sending = true
        defer { sending = false }
        do {
            try await session.call { try await work($0, id) }
        } catch let failure as MiseClient.Failure where failure.status == 404 {
            // Someone else in the house cleared it first.
        } catch {
            self.error = error.localizedDescription
            return
        }
        await load()
    }

    private func say(_ words: String) async {
        let content = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty, !sending else { return }
        sending = true
        defer { sending = false }
        do {
            chat = try await session.call { try await $0.say(content, in: context) }
            text = ""
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct MessageView: View {
    let message: Chat.Message

    var body: some View {
        switch message.role {
        case "user":
            Text(message.content)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 18))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 48)
        case "event":
            Text(message.content)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
        default:
            Self.bubble(emoji: message.emoji ?? "🍳", name: message.speaker ?? "Companions") {
                Text(Self.rich(message.content)).textSelection(.enabled)
            }
        }
    }

    /// The reply as it is being written.
    static func writing(_ draft: String?) -> some View {
        bubble(emoji: "🍳", name: "At the stove") {
            VStack(alignment: .leading, spacing: 6) {
                if let draft, !draft.isEmpty { Text(rich(draft)) }
                ProgressView()
            }
        }
    }

    private static func bubble(emoji: String, name: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(emoji) \(name)").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
            content()
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.border))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 32)
    }

    /// The chefs write a little Markdown (bold, lists); show it as such.
    private static func rich(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}
