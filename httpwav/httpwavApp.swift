import MobileFeature
import httpwavCore
import SwiftUI

@main
struct httpwavApp: App {
    @UIApplicationDelegateAdaptor(HomeScreenAppDelegate.self) private var appDelegate
    @State private var app = AppModel()

    var body: some Scene {
        MobileScene(app: app, updateShortcuts: MusicShortcuts.updateAppShortcutParameters)
    }
}

