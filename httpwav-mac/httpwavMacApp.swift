import MacFeature
import httpwavCore
import SwiftUI

@main
struct httpwavMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app = AppModel()

    var body: some Scene {
        MacScenes(app: app)
    }
}

