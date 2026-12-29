#if os(watchOS)
import SwiftUI
import Tokens

struct SignInScreen: View {
    @Environment(WatchModel.self) private var model
    @Environment(WatchNavigator.self) private var navigator

    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var error: String?
    @State private var isSigningIn = false

    var body: some View {
        Form {
            Section {
                TextField(WatchCopy.server, text: $address, prompt: Text(verbatim: "music.example.com"))
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField(WatchCopy.username, text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField(WatchCopy.password, text: $password)
                    .textContentType(.password)
            } footer: {
                if let error {
                    Text(error)
                        .foregroundStyle(Palette.warning)
                }
            }
            Button(action: signIn) {
                if isSigningIn {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Text(WatchCopy.signIn)
                        .frame(maxWidth: .infinity)
                }
            }
            .disabled(isSigningIn || [address, username, password].contains(where: \.isEmpty))
        }
        .navigationTitle(WatchCopy.signIn)
    }

    private func signIn() {
        error = nil
        isSigningIn = true
        Task {
            do {
                try await model.signIn(address: address, username: username, password: password)
                WatchHaptics.success()
                navigator.path = []
            } catch {
                WatchHaptics.failure()
                self.error = error.localizedDescription
            }
            isSigningIn = false
        }
    }
}
#endif
