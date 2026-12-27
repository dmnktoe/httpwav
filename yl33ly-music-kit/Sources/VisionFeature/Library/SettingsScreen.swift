#if os(visionOS)
import SwiftUI
import yl33lyMusicCore

struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var isAdding = false
    @State private var removing: Account?

    var body: some View {
        Form {
            Section("Servers") {
                ForEach(app.accounts, id: \.self) { account in
                    row(account)
                }
                Button("Add Server") { isAdding = true }
            }
            Section("Library") {
                Button("Sync Now") { app.refresh() }
                    .disabled(app.isSynchronizing)
                if let progress = app.syncProgress {
                    Text(verbatim: progress.label)
                        .foregroundStyle(.secondary)
                } else if let error = app.syncError {
                    Text(verbatim: error)
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                LabeledContent("Version") { Text(verbatim: AppProfile.version) }
            }
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $isAdding) {
            NavigationStack {
                SignInView { isAdding = false }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { isAdding = false }
                        }
                    }
            }
        }
        .confirmationDialog(
            "Remove the server “\(removingTitle)”?",
            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            titleVisibility: .visible, presenting: removing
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

    private var removingTitle: String { removing.map { app.accountList.title(for: $0) } ?? "" }

    private func row(_ account: Account) -> some View {
        let isActive = app.activeAccount == account
        return HStack {
            Button {
                guard !isActive else { return }
                Task { await app.switchTo(account) }
            } label: {
                Label {
                    Text(verbatim: app.accountList.title(for: account))
                } icon: {
                    Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                }
            }
            .accessibilityAddTraits(isActive ? .isSelected : [])
            Spacer()
            Button("Remove", systemImage: "trash", role: .destructive) { removing = account }
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
    }
}
#endif
