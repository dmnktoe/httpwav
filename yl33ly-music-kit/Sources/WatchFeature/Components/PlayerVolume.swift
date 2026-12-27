#if os(watchOS)
import SwiftUI
import WatchKit

struct PlayerVolume: WKInterfaceObjectRepresentable {
    let playsOnWatch: Bool

    func makeWKInterfaceObject(context: Context) -> WKInterfaceVolumeControl {
        WKInterfaceVolumeControl(origin: playsOnWatch ? .local : .companion)
    }

    func updateWKInterfaceObject(_ control: WKInterfaceVolumeControl, context: Context) {
        Task { @MainActor in control.focus() }
    }
}
#endif
