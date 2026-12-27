#if os(visionOS)
import SwiftUI
import Tokens
import yl33lyMusicCore

struct SignInView: View {
    var onDone: (() -> Void)? = nil

    @Environment(AppModel.self) private var app
    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var name = ""
    @State private var isConnecting = false
    @State private var error: String?
    @State private var formHeight = CGFloat.infinity

    private var canConnect: Bool {
        !isConnecting && !address.isEmpty && !username.isEmpty && !password.isEmpty
    }

    var body: some View {
        Form {
            Section {
                TextField("Server", text: $address, prompt: Text("music.example.com"))
                    .textContentType(.URL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                TextField("Username", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                SecureField("Password", text: $password)
                    .textContentType(.password)
                TextField("Name", text: $name, prompt: Text("Name (optional)"))
            } header: {
                VStack(spacing: Spacing.s) {
                    Text(onDone == nil ? "Welcome to\n**yl33ly Music**" : "Add a Server")
                        .font(.largeTitle)
                        .foregroundStyle(.primary)
                    Text("Sign in to your Navidrome server.")
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.xl)
            } footer: {
                if let message = error ?? (onDone == nil ? app.launchError : nil) {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Palette.error)
                } else {
                    Label("The password is saved in the keychain.", systemImage: "key.fill")
                }
            }
            Section {
                Button(action: connect) {
                    Text(isConnecting ? "Connecting…" : "Connect")
                        .frame(maxWidth: .infinity)
                }
                .disabled(!canConnect)
            }
        }
        .autocorrectionDisabled()
        .disabled(isConnecting)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            guard geometry.contentSize.height > 0 else { return .infinity }
            return geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom
        } action: { _, height in
            formHeight = height
        }
        .frame(maxWidth: Self.width, maxHeight: formHeight)
        .onSubmit(connect)
        .onAppear(perform: prefill)
    }

    private static let width: CGFloat = 560

    private func prefill() {
        guard onDone == nil else { return }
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
                try await app.addAccount(address: address, username: username, password: password, name: name)
                onDone?()
            } catch is CancellationError {
            } catch {
                self.error = error.localizedDescription
            }
            isConnecting = false
        }
    }
}
#endif
