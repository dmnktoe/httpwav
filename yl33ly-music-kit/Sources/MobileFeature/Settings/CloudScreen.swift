#if os(iOS)
import SwiftUI
import yl33lyMusicCore

struct CloudScreen: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var settings = app.settingsSync
        Form {
            if settings.isAvailable {
                Section {
                    Toggle("Sync Settings", isOn: $settings.isOn)
                } footer: {
                    Text("Appearance, Home, tabs and the equalizer are the same on your devices. When you turn this on, this device takes over the settings already in iCloud.")
                }
            }
            if app.sharedSignIns.isAvailable {
                Section {
                    Toggle("Share Sign-Ins", isOn: Binding { app.sharedSignIns.isOn } set: { app.setSharesSignIns($0) })
                } footer: {
                    if app.sharedSignIns.couldNotTurnOff {
                        Text("The passwords couldn’t be removed from iCloud Keychain. Try again later.")
                    } else {
                        Text("Your other devices offer your servers and sign in without the password, which is kept in iCloud Keychain. When you turn this off, the servers on this device are removed from iCloud Keychain and their passwords stay on this device only. Other devices stay signed in.")
                    }
                }
            }
        }
        .navigationTitle(Text(verbatim: "iCloud"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
