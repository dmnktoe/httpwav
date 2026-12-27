#if os(iOS)
import DesignSystem
import LibraryStore
import NavidromeKit
import yl33lyMusicCore
import SwiftUI
import Tokens

struct AlbumDetailScreen: View {
    let session: AppModel.Session
    let albumID: String

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(Navigator.self) private var navigator: Navigator?
    @State private var tracks: [TrackRow] = []
    @State private var isReady = false
    @State private var missingTracks = MissingTracksLookup()
    @State private var isShowingCover = false
    @AppStorage(SettingsKey.usesMusicBrainz, store: AppProfile.defaults) private var usesMusicBrainz = true
    @AppStorage(SettingsKey.showMissingAlbumTracks, store: AppProfile.defaults) private var showMissingAlbumTracks = false
    @Environment(\.openURL) private var openURL
    @Environment(\.showsRowSeparators) private var showsSeparators
    @Namespace private var coverTransition

    private struct AlbumRequest: Equatable {
        var id: String
        var retry: Int
    }

    private var entries: [AlbumListEntry] {
        guard case .matched(let missing, let placements) = missingTracks.match(tracks, byDefault: showMissingAlbumTracks) else {
            return AlbumListEntry.arrange(tracks, missing: [], placements: [:])
        }
        return AlbumListEntry.arrange(tracks, missing: missing, placements: placements)
    }

    private var playback: Playback { session.playback }
    private var album: AlbumRow? { session.content.albums.first { $0.id == albumID } }

    private var coverMaximum: CGFloat {
        verticalSizeClass == .compact ? CoverMetric.portrait : CoverMetric.heroMaximum
    }

    var body: some View {
        layout
            .navigationTitle(album?.name ?? "")
            .navigationSubtitle(album?.artist ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    downloadButton
                    albumMenu
                }
            }
            .task(id: session.content.revision) {
                tracks = await Self.albumTracks(albumID, in: session.content.tracks)
                isReady = true
            }
            .onChange(of: usesMusicBrainz, initial: true) { _, isOn in missingTracks.isAllowed = isOn }
            .task(id: AlbumRequest(id: albumID, retry: missingTracks.albumRetry)) {
                guard missingTracks.release?.id != albumID else { return }
                await missingTracks.loadAlbum { try await session.client.album(id: albumID).album }
            }
            .task(id: missingTracks.request(byDefault: showMissingAlbumTracks)) {
                await missingTracks.loadTracks(for: missingTracks.request(byDefault: showMissingAlbumTracks))
            }
            .overlay {
                if isReady, tracks.isEmpty {
                    ContentUnavailableView("Album Not Found", systemImage: "square.stack")
                }
            }
            .fullScreenCover(isPresented: $isShowingCover) {
                CoverViewer(
                    coverID: album?.coverArt,
                    title: album.map { $0.name.isEmpty ? String(localized: "Unknown Album") : $0.name } ?? "",
                    subtitle: album?.artist ?? "",
                    covers: session.covers
                )
                .navigationTransition(.zoom(sourceID: albumID, in: coverTransition))
            }
    }

    private var isSplit: Bool { sizeClass == .regular || verticalSizeClass == .compact }

    private var backdrop: HeaderBackdrop.Source { .covers(album?.coverArt.map { [$0] } ?? []) }

    @ViewBuilder
    private var layout: some View {
        if isSplit {
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                    header
                        .padding(.vertical, Spacing.l)
                }
                .frame(width: coverMaximum + 2 * Spacing.xxl)
                trackList(showsHeader: false)
                    .scrollContentBackground(.hidden)
            }
            .background(alignment: .top) {
                DetailHeroBackdrop(source: backdrop, covers: session.covers)
                    .ignoresSafeArea(edges: .horizontal)
            }
            .environment(\.usesCompactHeaders, false)
        } else {
            trackList(showsHeader: true)
        }
    }

    private func trackList(showsHeader: Bool) -> some View {
        List {
            if showsHeader {
                Section {
                    header
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                let shown = entries
                let hasDiscs = Set(shown.map(\.disc)).count > 1
                ForEach(Array(shown.enumerated()), id: \.offset) { row, entry in
                    if hasDiscs, row == 0 || shown[row - 1].disc != entry.disc {
                        Text("Disc \(entry.disc)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .listRowInsets(EdgeInsets(
                                top: row == 0 ? 0 : Spacing.xl, leading: Spacing.l, bottom: 0, trailing: Spacing.l
                            ))
                            .listRowSeparator(.hidden)
                    }
                    if let index = entry.index {
                        trackRow(tracks[index], at: index, number: entry.position)
                    } else if let missing = entry.missing {
                        missingRow(missing)
                    }
                }
            } footer: {
                if !tracks.isEmpty {
                    ListFooter(tracks: tracks, date: info.date, copyright: info.copyright)
                }
            }
            .listSectionSeparator(.hidden, edges: .bottom)
            .listRowBackground(showsHeader ? nil : Color.clear)
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
    }

    private func trackRow(_ track: TrackRow, at index: Int, number: Int) -> some View {
        Button {
            playback.play(trackIDs: tracks.map(\.id), startAt: index)
        } label: {
            TrackRowView(track: track, session: session, number: number)
        }
        .buttonStyle(.plain)
        .trackActions(track, session: session)
    }

    private func missingRow(_ track: ReleaseTrack) -> some View {
        MissingTrackLabel(number: track.number, title: track.title, duration: track.duration)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(track.title) — Not in Your Library"))
            .listRowSeparator(showsSeparators ? .automatic : .hidden)
    }

    private var albumMenu: some View {
        Menu("More", systemImage: "ellipsis") {
            Toggle("Show Missing Album Tracks", isOn: Binding(
                get: { missingTracks.isAvailable && missingTracks.isShown(byDefault: showMissingAlbumTracks) },
                set: { missingTracks.choice = $0 }
            ))
            .disabled(!missingTracks.isAvailable)

            if let status = missingTracks.status(of: tracks, byDefault: showMissingAlbumTracks) {
                Text(status)
            }
            if missingTracks.canRetry(byDefault: showMissingAlbumTracks) {
                Button("Try Again", systemImage: "arrow.clockwise") { missingTracks.retry() }
            }
            if let url = missingTracks.releaseURL {
                Divider()
                Button("MusicBrainz", systemImage: "arrow.up.right") { openURL(url) }
            }
        }
        .disabled(tracks.isEmpty)
    }

    private func artistLine(_ album: AlbumRow) -> some View {
        let artists = album.linkedArtists(in: tracks)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                ForEach(Array(artists.enumerated()), id: \.element.key) { index, artist in
                    if index > 0 {
                        Text(verbatim: artists.nameSeparator)
                            .foregroundStyle(.secondary)
                    }
                    Button(artist.name) { navigator?.show(.artist(key: artist.key, name: artist.name)) }
                        .foregroundStyle(.tint)
                }
            }
            .lineLimit(1)
            Menu {
                ForEach(artists) { artist in
                    Button(artist.name) { navigator?.show(.artist(key: artist.key, name: artist.name)) }
                }
            } label: {
                Text(album.artist)
                    .foregroundStyle(.tint)
            }
            .menuIndicator(.hidden)
        }
        .fontWeight(.medium)
        .buttonStyle(.plain)
    }

    private var header: some View {
        DetailHero(
            title: album?.name ?? "", coverID: album?.coverArt,
            backdrop: isSplit ? nil : backdrop, covers: session.covers
        ) {
            Button { isShowingCover = true } label: {
                CoverView(id: album?.coverArt, size: .large, covers: session.covers)
                    .clipShape(.rect(cornerRadius: Radius.artwork))
                    .matchedTransitionSource(id: albumID, in: coverTransition)
            }
            .buttonStyle(PressStyle())
            .disabled(album?.coverArt == nil)
            .accessibilityLabel(Text("Show Cover"))
        } details: {
            if let album {
                artistLine(album)
                Text(details(of: album))
            }
        } buttons: { tint in
            PlayShuffleButtons(
                emphasis: .tinted(tint),
                isPlaying: playback.track?.albumID == albumID && playback.isPlaying,
                play: {
                    if playback.track?.albumID == albumID {
                        playback.togglePlayPause()
                    } else {
                        playback.playInOrder(tracks.map(\.id))
                    }
                },
                shuffle: { playback.playShuffled(tracks.map(\.id)) }
            )
            .disabled(tracks.isEmpty)
        }
        .padding(.bottom, Spacing.l)
    }

    private var downloadButton: some View {
        KeepOfflineButton(
            isKept: session.downloads.isKept(album: albumID), trackIDs: tracks.map(\.id), downloads: session.downloads
        ) { kept in
            session.downloads.setKept(kept, album: albumID)
        }
    }

    private var info: ReleaseInfo {
        ReleaseInfo(release: missingTracks.release, album: album)
    }

    private func details(of album: AlbumRow) -> String {
        var parts = [info.kind.title]
        if let genre = album.genres.first { parts.append(genre) }
        if let year = info.year { parts.append(String(year)) }
        return parts.joined(separator: " · ")
    }

    @concurrent
    private nonisolated static func albumTracks(_ albumID: String, in tracks: [TrackRow]) async -> [TrackRow] {
        tracks.filter { $0.albumID == albumID }
            .sorted { (max($0.discNumber, 1), $0.trackNumber, $0.sortTitle) < (max($1.discNumber, 1), $1.trackNumber, $1.sortTitle) }
    }
}
#endif

