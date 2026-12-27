#if os(iOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct PlaylistHero: View {
    struct Badge {
        let title: LocalizedStringKey
        let systemImage: String
    }

    let title: String
    var badge: Badge?
    let details: String
    let coverIDs: [String]
    let trackIDs: [String]
    let session: AppModel.Session
    var summary: String?
    var bottomInset = Spacing.l

    var body: some View {
        VStack(spacing: Spacing.l) {
            hero
            if let summary {
                Text(verbatim: summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, DetailHeroMetrics.margin)
                    .transition(.opacity)
            }
        }
        .padding(.bottom, bottomInset)
    }

    private var hero: some View {
        DetailHero(title: title, coverID: coverIDs.first, backdrop: .covers(coverIDs), covers: session.covers) {
            PlaylistArtwork(coverIDs: CompilationMosaic.tiles(coverIDs), covers: session.covers)
                .clipShape(.rect(cornerRadius: Radius.artwork))
        } details: {
            if let badge {
                Label(badge.title, systemImage: badge.systemImage)
                    .labelIconToTitleSpacing(Spacing.xs)
                    .fontWeight(.medium)
            }
            Text(verbatim: details)
                .monospacedDigit()
                .contentTransition(.numericText())
        } buttons: { tint in
            TrackListPlayButtons(playback: session.playback, trackIDs: trackIDs, emphasis: .tinted(tint))
        }
    }
}

private struct PlaylistHeroBar: ViewModifier {
    let title: String
    let hasHero: Bool

    @State private var isPastHero = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.usesCompactHeaders) private var usesCompactHeaders

    func body(content: Content) -> some View {
        let threshold = DetailHeroMetrics.coverSide(verticalSizeClass, isCompact: usesCompactHeaders) + Spacing.xl
        content
            .scrollEdgeEffectStyle(.soft, for: .top)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > threshold
            } action: { _, isPast in
                isPastHero = isPast
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HeroBarTitle(title: title, isShown: !hasHero || isPastHero)
                }
            }
    }
}

extension View {
    func playlistHeroBar(title: String, hasHero: Bool) -> some View {
        modifier(PlaylistHeroBar(title: title, hasHero: hasHero))
    }
}
#endif
