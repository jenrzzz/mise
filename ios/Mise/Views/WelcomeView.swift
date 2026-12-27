import AuthenticationServices
import SwiftUI

/// Signed out: one button, which opens mise's sign-in in the system sheet.
struct WelcomeView: View {
    @Environment(Session.self) private var session
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @State private var serverURL = Config.serverURL
    @State private var signingIn = false
    @State private var error: String?
    @State private var showingServer = false

    var body: some View {
        // Fills the screen, and scrolls when large type or the keyboard needs more.
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 20) {
                    Spacer()
                    Text("Mise")
                        .font(.system(size: 56, weight: .bold, design: .serif))
                        .foregroundStyle(Theme.accent)
                    Text("Everything in its place.")
                        .font(.title3)
                    .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.muted)
                    Spacer()

                    Button {
                        Task { await signIn() }
                    } label: {
                        Group {
                            if signingIn { ProgressView().tint(.white) } else { Text("Sign in").bold() }
                        }
                        .frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(signingIn)

                    ErrorLine(text: error)

                    Text("With your household passkey. This phone gets its own key to the kitchen.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)

                    DisclosureGroup("Server", isExpanded: $showingServer) {
                        TextField("https://mise.example.com", text: $serverURL)
                            .keyboardType(.URL)
                            .textContentType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder)
                            .padding(.top, 6)
                    }
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                }
                .padding(28)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity, minHeight: screen.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.background)
    }

    private func signIn() async {
        signingIn = true
        error = nil
        defer { signingIn = false }
        do {
            try await session.signIn(serverURL: serverURL) { url in
                try await webAuthenticationSession.authenticate(using: url, callbackURLScheme: SignIn.callbackScheme)
            }
        } catch let cancelled as ASWebAuthenticationSessionError where cancelled.code == .canceledLogin {
            // Closed the sheet: nothing to say.
        } catch {
            self.error = error.localizedDescription
        }
    }
}
