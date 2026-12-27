#if os(visionOS)
import DesignSystem
import LibraryStore
import SwiftUI
import Tokens

struct SearchAlbumTile: View {
    let album: AlbumRow
    let covers: CoverArtCache

    var body: some View {
        AlbumTile(album: album, covers: covers)
            .frame(width: CoverMetric.shelf)
            .padding(Spacing.s)
            .contentShape(.hoverEffect, .rect(cornerRadius: Radius.artwork, style: .continuous))
            .hoverEffect(.lift)
    }
}
#endif
