#if os(iOS)
import Foundation
import LibraryStore
import yl33lyMusicCore

enum BackgroundDownloads {
    static weak var app: AppModel?

    static func handleEvents(for identifier: String) async {
        BackgroundTransfers.expectEvents(for: identifier)
        for _ in 0..<attempts where app == nil {
            try? await Task.sleep(for: interval)
        }
        await app?.start()
        await BackgroundTransfers.waitForEvents(for: identifier)
    }

    private static let attempts = 20
    private static let interval: Duration = .milliseconds(100)
}
#endif
