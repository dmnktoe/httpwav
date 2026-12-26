#if os(tvOS)
import yl33lyMusicCore
import SwiftUI
import Tokens

struct SignInView: View {
    enum Purpose: Hashable {
        case firstServer
        case anotherServer
        case newPassword
    }

    let purpose: Purpose
    var onDone: () -> Void = {}

    @Environment(AppModel.self) private var app

    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var name = ""
    @State private var isConnecting = false
    @State private var error: String?

    private var canConnect: Bool {
        guard !isConnecting, !password.isEmpty else { return false }
        return purpose == .newPassword || !address.isEmpty && !username.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                header
                VStack(spacing: Spacing.l) {
                    fields
                }
                .disabled(isConnecting)
                Label("The password is saved in the keychain.", systemImage: "key.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let message = error ?? (purpose == .firstServer ? app.launchError : nil) {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(Palette.error)
                }
                Button(action: connect) {
                    Text(isConnecting ? "Connecting…" : "Connect")
                        .frame(maxWidth: .infinity)
                }
                .disabled(!canConnect)
            }
            .frame(maxWidth: TVMetric.formColumn)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.xxl)
        }
        .onAppear(perform: prefill)
    }

    private var header: some View {
        VStack(spacing: Spacing.l) {
            Image("BrandIcon")
                .resizable()
                .scaledToFit()
                .frame(width: TVMetric.brandMark, height: TVMetric.brandMark)
                .accessibilityHidden(true)
            title
                .font(.title2)
                .multilineTextAlignment(.center)
            explanation
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var title: Text {
        switch purpose {
        case .firstServer: Text("Welcome to\n**yl33ly Music**")
        case .anotherServer: Text("Add a Server")
        case .newPassword: Text("Sign In Again")
        }
    }

    private var explanation: Text {
        switch purpose {
        case .firstServer: Text("Sign in to your Navidrome server.")
        case .anotherServer: Text("Sign in to another Navidrome server. You can switch between servers at any time.")
        case .newPassword: Text(verbatim: app.activeAccount.map { app.accountList.title(for: $0) } ?? "")
        }
    }

    @ViewBuilder
    private var fields: some View {
        if purpose != .newPassword {
            TextField("Server", text: $address, prompt: Text("music.example.com"))
                .textContentType(.URL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Username", text: $username)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        SecureField("Password", text: $password)
            .textContentType(.password)
        if purpose != .newPassword {
            TextField("Name", text: $name, prompt: Text("Name (optional)"))
        }
    }

    private func prefill() {
        guard purpose == .firstServer else { return }
        if let account = app.pendingAccount {
            address = account.baseURL.absoluteString
            username = account.username
        } else if let prefill = AppProfile.prefill {
            address = prefill.address
            username = prefill.username
            password = prefill.password
        }
    }

    private func connect() {
        guard canConnect else { return }
        isConnecting = true
        error = nil
        Task {
            do {
                switch purpose {
                case .firstServer:
                    try await app.signIn(address: address, username: username, password: password, name: name)
                case .anotherServer:
                    try await app.addAccount(address: address, username: username, password: password, name: name)
                case .newPassword:
                    try await app.updatePassword(password)
                }
                onDone()
            } catch is CancellationError {
            } catch {
                self.error = error.localizedDescription
            }
            isConnecting = false
        }
    }
}
#endif
