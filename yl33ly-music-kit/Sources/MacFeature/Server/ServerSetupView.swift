#if os(macOS)
import AppKit
import yl33lyMusicCore
import SwiftUI
import Tokens

struct ServerSetupView: View {
    var onDone: (() -> Void)? = nil

    @Environment(AppModel.self) private var app

    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var name = ""
    @State private var isConnecting = false
    @State private var error: String?
    @FocusState private var focus: Field?

    private enum Field {
        case address, username, password, name
    }

    private var canConnect: Bool {
        !isConnecting && !address.isEmpty && !username.isEmpty && !password.isEmpty
    }

    private var isAdding: Bool { onDone != nil }

    var body: some View {
        Group {
            if isAdding {
                signIn
                    .padding(Spacing.xxl)
            } else {
                welcome
            }
        }
        .onAppear(perform: prefill)
        .task { await watchOffers() }
    }

    // MARK: Welcome

    private var welcome: some View {
        HStack(spacing: Self.gutter) {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: Self.markSize, height: Self.markSize)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text("Welcome to\n**httpwav**")
                        .font(.system(size: TextSize.figure))
                        .tracking(-0.4)
                    Text("Your music, from your own server.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: Spacing.l) {
                    highlight("square.stack.fill", "Always at Hand", "Browse, sort and search without waiting, even when the server is out of reach.")
                    highlight("waveform", "Gapless Playback", "Albums play without a break, with crossfade and ReplayGain if you like.")
                    highlight("server.rack", "Several Servers", "Sign in to more than one server and switch between them at any time.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            signIn
                .frame(width: Self.cardWidth)
        }
        .padding(.horizontal, Self.gutter)
        .frame(maxWidth: Self.contentWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func highlight(_ symbol: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: Self.highlightSymbolWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Sign in

    private var signIn: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            if isAdding {
                VStack(spacing: Spacing.m) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: Self.sheetMarkSize, height: Self.sheetMarkSize)
                        .accessibilityHidden(true)
                    Text("Add a Server")
                        .font(.title.weight(.semibold))
                    Text("Sign in to another Navidrome server. You can switch between servers at any time.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            } else {
                Text("Sign In")
                    .font(.title2.weight(.semibold))
            }

            offers

            fields

            if let message = error ?? (isAdding ? nil : app.launchError) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Palette.error)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: Spacing.m) {
                if let onDone {
                    Button(action: onDone) {
                        Text("Cancel")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                }
                Button(action: connect) {
                    HStack(spacing: Spacing.s) {
                        if isConnecting {
                            ProgressView().controlSize(.small)
                        }
                        Text(isConnecting ? "Connecting…" : "Connect")
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(canConnect ? Palette.onAccent : Color.secondary)
                }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!canConnect)
            }
            .controlSize(.extraLarge)
            .fontWeight(.semibold)

            Label(app.passwordNote, systemImage: "key.fill")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var offers: some View {
        let offers = app.sharedSignIns.offers
        if !offers.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("From iCloud Keychain")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Spacing.l)
                VStack(spacing: 0) {
                    ForEach(offers) { offer in
                        if offer != offers.first { Divider().padding(.leading, Self.fieldDividerInset) }
                        SignInOfferRow(offer: offer, signIn: { connect(offer) }, forget: { forget(offer) })
                            .frame(minHeight: Self.fieldHeight)
                            .padding(.leading, Spacing.l)
                            .padding(.trailing, Spacing.s)
                    }
                }
                .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: Radius.artwork, style: .continuous))
                .disabled(isConnecting)
            }
        }
    }

    private var fields: some View {
        VStack(spacing: 0) {
            field("server.rack", .address) {
                TextField("Server", text: $address, prompt: Text("music.example.com"))
                    .textContentType(.URL)
            }
            Divider().padding(.leading, Self.fieldDividerInset)
            field("person.fill", .username) {
                TextField("Username", text: $username)
                    .textContentType(.username)
            }
            Divider().padding(.leading, Self.fieldDividerInset)
            field("lock.fill", .password) {
                SecureField("Password", text: $password)
                    .textContentType(.password)
            }
            Divider().padding(.leading, Self.fieldDividerInset)
            field("tag.fill", .name) {
                TextField("Name", text: $name, prompt: Text("Name (optional)"))
            }
        }
        .textFieldStyle(.plain)
        .autocorrectionDisabled()
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: Radius.artwork, style: .continuous))
        .onSubmit(connect)
        .disabled(isConnecting)
    }

    private func field(_ symbol: String, _ field: Field, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: symbol)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(width: Self.fieldSymbolWidth)
                .accessibilityHidden(true)
            content()
                .focused($focus, equals: field)
        }
        .padding(.horizontal, Spacing.l)
        .frame(height: Self.fieldHeight)
        .contentShape(.rect)
        .onTapGesture { focus = field }
    }

    private static let contentWidth: CGFloat = 1080
    private static let gutter: CGFloat = 64
    private static let markSize: CGFloat = 112
    private static let sheetMarkSize: CGFloat = 80
    private static let highlightSymbolWidth: CGFloat = 32
    private static let cardWidth: CGFloat = 380
    private static let fieldHeight: CGFloat = 38
    private static let fieldSymbolWidth: CGFloat = 20
    private static let fieldDividerInset: CGFloat = Spacing.l + fieldSymbolWidth + Spacing.m

    // MARK: Actions

    private func connect(_ offer: SharedSignIns.Offer) {
        connect {
            try await app.signIn(with: offer)
            onDone?()
        }
    }

    private func forget(_ offer: SharedSignIns.Offer) {
        do {
            try app.forget(offer)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func watchOffers() async {
        while !Task.isCancelled {
            app.updateSignInOffers()
            try? await Task.sleep(for: Self.offerInterval)
        }
    }

    private static let offerInterval: Duration = .seconds(3)

    private func prefill() {
        if isAdding {
            focus = .address
        } else if let account = app.pendingAccount {
            address = account.baseURL.absoluteString
            username = account.username
            focus = .password
        } else if let prefill = AppProfile.prefill {
            address = prefill.address
            username = prefill.username
            password = prefill.password
        } else {
            focus = .address
        }
    }

    private func connect() {
        guard canConnect else { return }
        connect {
            try await app.addAccount(address: address, username: username, password: password, name: name)
            onDone?()
        }
    }

    private func connect(using signIn: @escaping () async throws -> Void) {
        guard !isConnecting else { return }
        isConnecting = true
        error = nil
        Task {
            do {
                try await signIn()
            } catch is CancellationError {
            } catch {
                self.error = error.localizedDescription
            }
            isConnecting = false
        }
    }
}

private struct SignInOfferRow: View {
    let offer: SharedSignIns.Offer
    let signIn: () -> Void
    let forget: () -> Void

    var body: some View {
        HStack(spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: offer.title)
                    .lineLimit(1)
                Text(verbatim: "\(offer.account.username) · \(offer.account.displayName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button("Sign In", action: signIn)
                .buttonStyle(.glass)
                .fontWeight(.semibold)
            Menu("More", systemImage: "ellipsis") {
                Button("Remove from iCloud Keychain", systemImage: "trash", role: .destructive, action: forget)
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.vertical, Spacing.s)
    }
}
#endif
