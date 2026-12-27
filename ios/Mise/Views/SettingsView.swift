import SwiftUI

/// Who is signed in, where, and the way out.
struct SettingsView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var signingOut = false
    @State private var confirming = false

    var body: some View {
        NavigationStack {
            Form {
                Group {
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
                            confirming = true
                        } label: {
                            if signingOut { ProgressView() } else { Text("Sign out") }
                        }
                        .disabled(signingOut)
                        .confirmationDialog("Sign out of Mise?", isPresented: $confirming, titleVisibility: .visible) {
                            Button("Sign out", role: .destructive) {
                                signingOut = true
                                Task { await session.signOut() }
                            }
                        }
                    } footer: {
                        Text("Signing out ends this phone's key. Mise \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")")
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .kitchen()
            .closesForLinks()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task { await session.loadMe() }
        }
    }
}
