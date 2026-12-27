import SwiftUI
import TVFeature
import yl33lyMusicCore

@main
struct yl33lyMusicTVApp: App {
    @State private var app = AppModel()

    var body: some Scene {
        TVScene(app: app)
    }
}
