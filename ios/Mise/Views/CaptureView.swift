import SwiftUI

/// What the capture sheet starts with: nothing, or what failed last time.
struct CaptureDraft: Identifiable {
    let id = UUID()
    var input = ""
    /// The failed capture this one is another go at.
    var replacing: Int?
}

/// Hand the chefs a recipe in whatever form it is in: a link, a pasted
/// page, rough notes, "that lemony chicken thing". They write it up in the
/// background; the recipes list shows how they are getting on.
struct CaptureView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var input: String
    @State private var sending = false
    @State private var error: String?
    @FocusState private var focused: Bool
    let sent: () async -> Void

    init(draft: CaptureDraft, sent: @escaping () async -> Void) {
        _input = State(initialValue: draft.input)
        self.sent = sent
    }

    private var trimmed: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextEditor(text: $input)
                            .scrollContentBackground(.hidden)
                            .focused($focused)
                            .frame(minHeight: 180)
                            .overlay(alignment: .topLeading) {
                                if input.isEmpty {
                                    Text("Paste a recipe, a link, or describe the dish…")
                                        .foregroundStyle(.tertiary)
                                        .padding(.top, 8)
                                        .padding(.leading, 5)
                                        .allowsHitTesting(false)
                                }
                            }
                    } footer: {
                        VStack(alignment: .leading, spacing: 6) {
                            if session.ai {
                                Text("Saffron reads it and writes up the ingredients and steps. It takes about a minute, and you don't have to wait here.")
                            } else {
                                Text("The chefs are out: the server has no AI key, so there is nobody to read this.").foregroundStyle(.orange)
                            }
                            ErrorLine(text: error)
                        }
                    }

                    Section {
                        PasteButton(payloadType: String.self) { strings in
                            if let pasted = strings.first { input = pasted }
                        }
                        .labelStyle(.titleAndIcon)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .kitchen()
            .closesForLinks(unless: !trimmed.isEmpty)
            .navigationTitle("Add a recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if sending {
                        ProgressView()
                    } else {
                        Button("Send") { Task { await send() } }
                            .bold()
                            .disabled(trimmed.isEmpty || !session.ai)
                    }
                }
            }
            .onAppear { focused = input.isEmpty }
        }
    }

    private func send() async {
        sending = true
        defer { sending = false }
        do {
            _ = try await session.call { try await $0.capture(trimmed) }
            await sent()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
