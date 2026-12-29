#if os(watchOS)
import SwiftUI
import Tokens
import WatchLink

struct LibraryScreen: View {
    @Environment(WatchModel.self) private var model
    @Environment(WatchNavigator.self) private var navigator
    @State private var isAskingToSignOut = false

    var body: some View {
        Group {
            if model.account == nil {
                ConnectView(message: model.snapshot == nil ? WatchCopy.openOnPhone : WatchCopy.signInOnPhone)
            } else {
                list
            }
        }
        .navigationTitle(WatchCopy.library)
    }

    private var list: some View {
        let library = model.library
        let player = model.player
        return List {
            if !model.isReachable, model.ownAccount == nil {
                DisconnectedRow(hint: model.isDirect ? WatchCopy.playsHereHint : WatchCopy.notConnectedHint)
            }
            if let item = player.item {
                Button {
                    navigator.showPlayer()
                } label: {
                    NowPlayingCard(item: item, isPlaying: player.isPlaying)
                }
                .listRowBackground(TintedRowBackground(tint: model.artwork?.id == item.cover ? model.artwork?.tint : nil))
            }
            if !library.recentAlbums.isEmpty {
                Section {
                    Shelf(items: library.recentAlbums) { .collection(.album($0.id), title: $0.title) }
                } header: {
                    Text(WatchCopy.recentlyPlayed)
                }
            }
            if !library.mixes.isEmpty {
                Section {
                    Shelf(items: library.mixes) { .collection(.playlist($0.id), title: $0.title) }
                } header: {
                    Text(WatchCopy.madeForYou)
                }
            }
            if !model.songs.shelf.lists.isEmpty {
                NavigationLink(value: WatchRoute.kept) {
                    LibraryRow(title: WatchCopy.onThisWatch, systemImage: "applewatch", tint: Palette.accent)
                }
            }
            Section {
                ForEach(library.smartLists.filter { $0.count > 0 }) { summary in
                    NavigationLink(value: WatchRoute.collection(.smartList(summary.list), title: WatchCopy.title(summary.list))) {
                        LibraryRow(
                            title: WatchCopy.title(summary.list), systemImage: WatchCopy.systemImage(summary.list),
                            tint: summary.list == .favorites ? Palette.favorite : Palette.accent
                        )
                    }
                }
                if !library.playlists.isEmpty {
                    NavigationLink(value: WatchRoute.playlists) {
                        LibraryRow(title: WatchCopy.playlists, systemImage: "music.note.list", tint: Palette.accent)
                    }
                }
                if !library.stations.isEmpty {
                    NavigationLink(value: WatchRoute.stations) {
                        LibraryRow(title: WatchCopy.radio, systemImage: "dot.radiowaves.left.and.right", tint: Palette.accent)
                    }
                }
            } footer: {
                footer(isEmpty: library.isEmpty)
            }
            if model.snapshot?.account == nil, model.ownAccount != nil {
                Button(WatchCopy.signOut, role: .destructive) { isAskingToSignOut = true }
            }
        }
        .confirmationDialog(WatchCopy.signOut, isPresented: $isAskingToSignOut) {
            Button(WatchCopy.signOut, role: .destructive) { model.signOut() }
        } message: {
            Text(WatchCopy.signOutMessage)
        }
    }

    @ViewBuilder
    private func footer(isEmpty: Bool) -> some View {
        if isEmpty {
            Text(WatchCopy.emptyLibrary)
        } else if let account = model.account {
            Text(account.name)
        }
    }
}

private struct LibraryRow: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: systemImage)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .frame(width: Self.icon)
                .accessibilityHidden(true)
            Text(title)
        }
    }

    private static let icon: CGFloat = 24
}

private struct NowPlayingCard: View {
    let item: WatchNowPlaying
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: Spacing.s) {
            CoverImage(
                id: item.cover, pixels: WatchWire.artworkPixels,
                systemImage: item.isLive ? "dot.radiowaves.left.and.right" : "music.note"
            )
            .frame(width: Self.cover, height: Self.cover)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.title)
                    .font(.headline)
                    .lineLimit(1)
                Text(item.subtitle)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(Emphasis.secondaryOnArtwork))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            LevelBars(isAnimating: isPlaying)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(WatchCopy.nowPlaying): \(item.title), \(item.subtitle)"))
    }

    private static let cover: CGFloat = 36
}

private struct Shelf: View {
    let items: [WatchItem]
    let route: (WatchItem) -> WatchRoute

    @Environment(WatchNavigator.self) private var navigator

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Spacing.s) {
                ForEach(items) { item in
                    Button {
                        navigator.open(route(item))
                    } label: {
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            CoverImage(
                                id: item.cover, pixels: WatchWire.artworkPixels, cornerRadius: Radius.tile,
                                systemImage: "music.note.list"
                            )
                            .frame(width: Self.cover, height: Self.cover)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(item.title)
                                    .font(.caption)
                                    .lineLimit(1)
                                Text(subtitle(item))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .frame(width: Self.cover, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .contentMargins(.horizontal, Spacing.m, for: .scrollContent)
        .scrollIndicators(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private func subtitle(_ item: WatchItem) -> String {
        if !item.subtitle.isEmpty { return item.subtitle }
        return item.count.map(WatchCopy.songs) ?? ""
    }

    private static let cover: CGFloat = 84
}

private struct DisconnectedRow: View {
    let hint: String

    var body: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: "iphone.slash")
                .foregroundStyle(Palette.warning)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(WatchCopy.notConnected)
                    .font(.footnote.weight(.semibold))
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .listRowBackground(Color.clear)
        .accessibilityElement(children: .combine)
    }
}

private struct ConnectView: View {
    let message: String

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.m) {
                Image("BrandIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: Self.icon, height: Self.icon)
                    .accessibilityHidden(true)
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                NavigationLink(WatchCopy.signIn, value: WatchRoute.signIn)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.s)
        }
    }

    private static let icon: CGFloat = 64
}
#endif
