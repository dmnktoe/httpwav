#if os(visionOS)
import SwiftUI
import yl33lyMusicCore

struct TurntableButton: View {
    @Environment(VisionModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        let isOpen = model.turntableSceneID != nil
        Button(isOpen ? "Close Turntable" : "Open Turntable", systemImage: "opticaldisc") {
            if isOpen {
                dismissWindow(id: VisionSpace.turntable)
            } else {
                openWindow(id: VisionSpace.turntable)
            }
        }
        .help(isOpen ? "Close Turntable" : "Open Turntable")
    }
}

struct RecordRoomButton: View {
    @Environment(VisionModel.self) private var model
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @State private var isMoving = false

    var body: some View {
        Button(
            model.isRoomOpen ? "Leave Record Room" : "Enter Record Room",
            systemImage: model.isRoomOpen ? "arrow.down.right.and.arrow.up.left" : "visionpro"
        ) {
            isMoving = true
            Task {
                if model.isRoomOpen {
                    await dismissImmersiveSpace()
                } else {
                    _ = await openImmersiveSpace(id: VisionSpace.room)
                }
                isMoving = false
            }
        }
        .disabled(isMoving)
        .help(model.isRoomOpen ? "Leave Record Room" : "Enter Record Room")
    }
}
#endif
