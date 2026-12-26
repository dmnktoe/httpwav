#if os(tvOS)
import yl33lyMusicCore
import SwiftUI

struct SettingsScreen: View {
    let session: AppModel.Session

    @Environment(AppModel.self) private var app
    @AppStorage(SettingsKey.streamingQuality) private var streamingQuality = 0
    @AppStorage(SettingsKey.crossfade) private var crossfade = false
    @AppStorage(SettingsKey.usesStationWebsites) private var usesStationWebsites = true
    @State private var selected: Account?
    @State private var removing: Account?
    @State private var signIn: SignInRequest?

    private struct SignInRequest: Identifiable {
        let purpose: SignInView.Purpose
        var id: SignInView.Purpose { purpose }
    }

    var body: some View {
        Form {
            serversSection
            synchronizationSection
            playbackSection
            Section {
                Toggle(OutsideService.stationWebsites.title, isOn: $usesStationWebsites)
            } footer: {
                Text(verbatim: OutsideService.stationWebsites.privacyNote)
            }
            Section {
                LabeledContent("Version", value: AppProfile.version)
            }
        }
        .frame(maxWidth: TVMetric.formColumn)
        .frame(maxWidth: .infinity)
        .onChange(of: crossfade) { session.playback.playbackSettingsChanged() }
        .onChange(of: usesStationWebsites) { _, isOn in
            if !isOn { OutsideService.stationWebsites.cancelRequests() }
        }
        .fullScreenCover(item: $signIn) { request in
            SignInView(purpose: request.purpose) { signIn = nil }
        }
        .confirmationDialog(
            title(of: selected), isPresented: isPresented($selected), titleVisibility: .visible, presenting: selected
        ) { account in
            if account == app.activeAccount {
                Button("Sign In Again") { signIn = SignInRequest(purpose: .newPassword) }
            } else {
                Button("Switch") {
                    Task { await app.switchTo(account) }
                }
            }
            Button("Remove Server", role: .destructive) { removing = account }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Remove the server “\(title(of: removing))”?", isPresented: isPresented($removing), titleVisibility: .visible,
            presenting: removing
        ) { account in
            Button("Remove") {
                Task { await app.remove(account, deletingData: false) }
            }
            Button("Remove and Delete Local Data", role: .destructive) {
                Task { await app.remove(account, deletingData: true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The password is removed from the keychain. The music on the server isn’t affected.")
        }
    }

    private var serversSection: some View {
        Section("Servers") {
            ForEach(app.accounts, id: \.self) { account in
                Button { selected = account } label: {
                    LabeledContent {
                        if account == app.activeAccount {
                            Image(systemName: "checkmark")
                                .accessibilityHidden(true)
                        }
                    } label: {
                        Text(verbatim: app.accountList.title(for: account))
                        Text(verbatim: account.baseURL.absoluteString)
                    }
                }
                .accessibilityAddTraits(account == app.activeAccount ? .isSelected : [])
            }
            Button("Add Server") { signIn = SignInRequest(purpose: .anotherServer) }
        }
    }

    private var synchronizationSection: some View {
        Section {
            Button("Sync Now") { app.refresh() }
                .disabled(app.isSynchronizing)
        } header: {
            Text("Synchronization")
        } footer: {
            if let progress = app.syncProgress {
                Text(verbatim: progress.label)
            } else if let error = app.syncError {
                Text(verbatim: error)
            } else if let last = app.lastRefresh {
                Text("Last synced: \(last.formatted(date: .abbreviated, time: .shortened))")
            }
        }
    }

    private var playbackSection: some View {
        Section {
            Picker("Streaming Quality", selection: $streamingQuality) {
                ForEach(StreamingQuality.allCases) { option in
                    Text(verbatim: option.title).tag(option.rawValue)
                }
            }
            Toggle("Crossfade Songs", isOn: $crossfade)
        } header: {
            Text("Playback")
        } footer: {
            Text("Consecutive songs from the same album are never crossfaded; they play without a gap.")
        }
    }

    private func title(of account: Account?) -> String {
        account.map { app.accountList.title(for: $0) } ?? ""
    }

    private func isPresented(_ account: Binding<Account?>) -> Binding<Bool> {
        Binding(get: { account.wrappedValue != nil }, set: { if !$0 { account.wrappedValue = nil } })
    }
}
#endif
