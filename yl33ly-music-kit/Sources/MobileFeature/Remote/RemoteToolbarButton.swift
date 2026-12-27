#if os(iOS)
import yl33lyMusicCore
import SwiftUI
import Tokens

private struct RemoteToolbarButton: ViewModifier {
    let session: AppModel.Session

    @State private var remote = RemoteControl.shared
    @State private var showsDevices = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .toolbar {
                if let device = remote.active {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showsDevices = true } label: {
                            Label("Playing on \(device.name)", systemImage: RemoteDevicesSheet.symbol(for: device.name))
                                .labelStyle(.iconOnly)
                                .symbolEffect(.breathe, isActive: device.player.isPlaying && !reduceMotion)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(Palette.control)
                        .accessibilityHint(Text("Devices"))
                    }
                }
            }
            .sheet(isPresented: $showsDevices) {
                RemoteDevicesSheet(session: session)
            }
    }
}

extension View {
    func remoteToolbarButton(session: AppModel.Session) -> some View {
        modifier(RemoteToolbarButton(session: session))
    }
}
#endif
