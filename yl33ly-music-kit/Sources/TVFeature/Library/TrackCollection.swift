#if os(tvOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct TrackSection: Identifiable {
    let id: Int
    var title: String?
    var tracks: [TrackRow]
}

struct TrackCollection<Artwork: View>: View {
    let session: AppModel.Session
    let title: String
    var subtitle = ""
    var year = 0
    let sections: [TrackSection]
    var isAlbum = false
    @ViewBuilder let artwork: Artwork

    @Environment(PlayerPresenter.self) private var player

    private var playback: Playback { session.playback }
    private var tracks: [TrackRow] { sections.flatMap(\.tracks) }

    var body: some View {
        let ids = tracks.map(\.id)
        HStack(alignment: .top, spacing: TVMetric.sectionGap) {
            header(ids: ids)
                .frame(width: TVMetric.headerColumn)
                .focusSection()
            list(ids: ids)
                .focusSection()
        }
    }

    private func header(ids: [String]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            artwork
                .cardArtwork()
                .elevation(.artwork)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(verbatim: title)
                    .headlineText(size: TextSize.headline)
                    .lineLimit(2)
                if !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(verbatim: details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            PlayButtons(session: session, trackIDs: ids)
        }
    }

    private var details: String {
        let year = year > 0 ? [String(year)] : []
        let length = Formats.totalDuration(seconds: tracks.reduce(0) { $0 + $1.duration })
        return (year + [Formats.songCount(tracks.count), length]).joined(separator: " · ")
    }

    private func list(ids: [String]) -> some View {
        List {
            ForEach(sections) { section in
                Section {
                    let offset = firstIndex(of: section)
                    ForEach(Array(section.tracks.enumerated()), id: \.offset) { index, track in
                        Button {
                            playback.play(trackIDs: ids, startAt: offset + index)
                            player.present()
                        } label: {
                            TrackLine(
                                track: track, number: isAlbum ? track.trackNumber : nil,
                                isCurrent: playback.track?.id == track.id, isPlaying: playback.isPlaying,
                                covers: session.covers
                            )
                        }
                        .contextMenu {
                            TrackMenu(track: track, session: session)
                        }
                    }
                } header: {
                    if let title = section.title {
                        Text(verbatim: title)
                    }
                }
            }
        }
    }

    private func firstIndex(of section: TrackSection) -> Int {
        sections.prefix { $0.id != section.id }.reduce(0) { $0 + $1.tracks.count }
    }
}

struct PlayButtons: View {
    let session: AppModel.Session
    let trackIDs: [String]

    @Environment(PlayerPresenter.self) private var player

    private var playback: Playback { session.playback }

    var body: some View {
        let isCurrent = playback.isPlaying(fromAnyOrderOf: trackIDs)
        let isPlaying = isCurrent && playback.isPlaying
        HStack(spacing: Spacing.xl) {
            Button(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill") {
                if isCurrent {
                    playback.togglePlayPause()
                } else {
                    playback.playInOrder(trackIDs)
                    player.present()
                }
            }
            Button("Shuffle", systemImage: "shuffle") {
                playback.playShuffled(trackIDs)
                player.present()
            }
            .labelStyle(.iconOnly)
        }
        .disabled(trackIDs.isEmpty)
    }
}

struct TrackLine: View {
    let track: TrackRow
    let number: Int?
    let isCurrent: Bool
    let isPlaying: Bool
    let covers: CoverArtCache

    var body: some View {
        HStack(spacing: Spacing.xl) {
            leading
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: track.title)
                Text(verbatim: track.artist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: Spacing.l)
            if track.isStarred {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundStyle(Palette.favorite)
                    .accessibilityLabel("Favorite")
            }
            Text(verbatim: Formats.trackTime(seconds: track.duration))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    @ViewBuilder
    private var leading: some View {
        if let number {
            Group {
                if isCurrent {
                    SpeakerSymbol(isPlaying: isPlaying)
                } else {
                    Text(verbatim: number > 0 ? String(number) : "")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: TVMetric.rowNumber)
        } else {
            CoverView(id: track.coverArt, size: .grid, covers: covers)
                .frame(width: TVMetric.rowCover, height: TVMetric.rowCover)
                .overlay {
                    if isCurrent {
                        SpeakerSymbol(isPlaying: isPlaying)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.black.opacity(Self.currentDim))
                    }
                }
                .clipShape(.rect(cornerRadius: Radius.thumbnail, style: .continuous))
        }
    }

    private static let currentDim = 0.45
}
#endif
