#if os(macOS)
import SwiftUI

struct UpdateCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .help) {
            Button("Release Notes") { openWindow(id: ReleaseNotesWindow.id) }
        }
    }
}
#endif
