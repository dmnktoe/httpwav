#if os(macOS)
import DesignSystem
import yl33lyMusicCore
import SwiftUI
import Tokens

struct HeaderDownloadButton: View {
    enum Collection: Hashable {
        case album(String)
        case playlist(String)
        case smartList(SmartList)
        case smartPlaylist(String)
    }

    let collection: Collection
    let trackIDs: [String]
    let downloads: DownloadsModel

    @State private var isConfirmingRemoval = false

    private var isKept: Bool {
        switch collection {
        case .album(let id): downloads.isKept(album: id)
        case .playlist(let id): downloads.isKept(playlist: id)
        case .smartList(let list): downloads.isKept(smartList: list)
        case .smartPlaylist(let id): downloads.isKept(smartPlaylist: id)
        }
    }

    private func setKept(_ kept: Bool) {
        switch collection {
        case .album(let id): downloads.setKept(kept, album: id)
        case .playlist(let id): downloads.setKept(kept, playlist: id)
        case .smartList(let list): downloads.setKept(kept, smartList: list)
        case .smartPlaylist(let id): downloads.setKept(kept, smartPlaylist: id)
        }
    }

    var body: some View {
        let isKept = isKept
        let isLoading = isKept && downloads.isTransferring(trackIDs)
        let progress = isLoading ? downloads.progress(of: trackIDs) : 0
        let isDisabled = !isKept && trackIDs.isEmpty
        Button {
            if isKept { isConfirmingRemoval = true } else { setKept(true) }
        } label: {
            Group {
                if isLoading {
                    DownloadRing(progress: progress, side: Self.ringSide)
                } else {
                    Image(systemName: isKept ? "arrow.down.circle.fill" : "arrow.down.circle")
                        .font(.system(size: Self.glyphSize, weight: .semibold))
                        .foregroundStyle(isKept ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .symbolReplacement()
                }
            }
            .frame(width: Self.side, height: Self.side)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .modifier(ToolbarHover())
        .glassEffect(.regular.interactive(), in: .circle)
        .pointerStyle(isDisabled ? .default : .link)
        .disabled(isDisabled)
        .help(isKept ? Text("Remove Download") : Text("Download"))
        .accessibilityLabel(isKept ? Text("Remove Download") : Text("Download"))
        .accessibilityValue(isLoading ? Text(progress, format: .percent.precision(.fractionLength(0))) : Text(verbatim: ""))
        .confirmationDialog("Remove the downloaded songs?", isPresented: $isConfirmingRemoval) {
            Button("Remove Download", role: .destructive) { setKept(false) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They stay on the server and can be downloaded again.")
        }
    }

    private static let side: CGFloat = 28
    private static let ringSide: CGFloat = 18
    private static let glyphSize: CGFloat = 14
}
#endif
