import SwiftUI
import WatchFeature

@main
struct httpwavWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WatchScene(model: model)
    }
}
