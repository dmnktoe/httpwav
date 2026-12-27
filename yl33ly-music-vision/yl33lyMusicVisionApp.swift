import SwiftUI
import VisionFeature
import yl33lyMusicCore

@main
struct yl33lyMusicVisionApp: App {
    @State private var app = AppModel()
    @State private var model = VisionModel()

    var body: some Scene {
        VisionScene(app: app, model: model)
    }
}
