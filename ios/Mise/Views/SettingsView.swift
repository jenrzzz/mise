import SwiftUI

/// Who is signed in, where, and the way out.
struct SettingsView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var signingOut = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Signed in") {
                    LabeledContent("As", value: session.me?.user.name ?? "…")
                    LabeledContent("Kitchen", value: session.me?.household ?? "…")
                    LabeledContent("This device", value: session.me?.surface.replacingOccurrences(of: "app:", with: "") ?? "…")
                    LabeledContent("Server", value: session.client?.baseURL.host ?? "")
                }

                if session.me?.ai == false {
                    Section {
                        Label("The chefs are out: the server has no AI key, so capturing, refining and chat are off.", systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        signingOut = true
                        Task { await session.signOut() }
                    } label: {
                        if signingOut { ProgressView() } else { Text("Sign out") }
                    }
                    .disabled(signingOut)
                } footer: {
                    Text("Signing out ends this phone's key. Mise \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task { await session.loadMe() }
        }
    }
}
