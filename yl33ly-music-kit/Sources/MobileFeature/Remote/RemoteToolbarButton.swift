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
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showsDevices = true } label: {
                            Label("Playing on \(device.name)", systemImage: RemoteDevicesSheet.symbol(for: device.name))
                                .labelStyle(.iconOnly)
                                .symbolRenderingMode(.monochrome)
                                .symbolEffect(.breathe, isActive: device.player.isPlaying && !reduceMotion)
                                .font(.body.weight(.medium))
                                .foregroundStyle(Palette.control)
                                .frame(width: Self.side, height: Self.side)
                                .contentShape(.circle)
                                .glassEffect(.regular.tint(Palette.control.opacity(Self.tint)).interactive(), in: .circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text("Devices"))
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
            .sheet(isPresented: $showsDevices) {
                RemoteDevicesSheet(session: session)
            }
    }

    private static let side: CGFloat = 44
    private static let tint = 0.18
}

extension View {
    func remoteToolbarButton(session: AppModel.Session) -> some View {
        modifier(RemoteToolbarButton(session: session))
    }
}
#endif
