#if os(macOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct PlaylistHeader<Accessory: View>: View {
    let title: String
    let trackIDs: [String]
    let session: AppModel.Session
    var details: String?
    var accent: Color?
    @ViewBuilder let accessory: Accessory

    @State private var artworkAccent = HeaderAccentState()
    @AppStorage(SettingsKey.headerCoverColors, store: AppProfile.defaults) private var usesCoverColors = false

    private var rows: [TrackRow] { session.content.rows(for: trackIDs) }

    private var coverIDs: [String] {
        PlaylistArtwork.coverIDs(of: rows.prefix(HeaderMetrics.sampledRows))
    }

    private var summary: String {
        guard !rows.isEmpty else { return "" }
        let duration = rows.reduce(0) { $0 + $1.duration }
        return [Formats.songCount(rows.count), Formats.totalDuration(seconds: duration)].joined(separator: " · ")
    }

    var body: some View {
        let coverIDs = coverIDs
        let coverAccent = usesCoverColors ? artworkAccent.value(for: coverIDs.first, covers: session.covers) : nil
        HStack(spacing: Spacing.xxl) {
            PlaylistArtwork(coverIDs: CompilationMosaic.tiles(coverIDs), covers: session.covers)
                .frame(width: HeaderMetrics.artworkSide, height: HeaderMetrics.artworkSide)
                .clipShape(.rect(cornerRadius: Radius.artwork))
                .elevation(.tile)
            PlaylistHeaderText(
                title: title, details: details ?? summary, accent: accent ?? HeaderAccents.color(coverAccent),
                trackIDs: rows.map(\.id), playback: session.playback
            )
            .layoutPriority(1)
            Spacer(minLength: 0)
            accessory
        }
        .modifier(DetailHeaderInsets())
        .coverHeader(coverIDs, covers: session.covers)
        .task(id: coverIDs.first) {
            let resolved = await HeaderAccents.accent(of: coverIDs.first, covers: session.covers)
            guard !Task.isCancelled else { return }
            artworkAccent.update(resolved, for: coverIDs.first)
        }
    }
}

extension PlaylistHeader where Accessory == EmptyView {
    init(title: String, trackIDs: [String], session: AppModel.Session, details: String? = nil, accent: Color? = nil) {
        self.init(title: title, trackIDs: trackIDs, session: session, details: details, accent: accent) { EmptyView() }
    }
}

enum HeaderMetrics {
    static let artworkSide: CGFloat = 188
    static let buttonsWidth: CGFloat = 280
    static let height = artworkSide + DetailHeaderInsets.top + DetailHeaderInsets.bottom
    static let sampledRows = 60
}

private struct CoverHeader: ViewModifier {
    let coverIDs: [String]
    let covers: CoverArtCache
    let bleed: CGFloat

    @State private var resolved: HeaderBackdrop?
    @AppStorage(SettingsKey.headerCoverColors, store: AppProfile.defaults) private var usesCoverColors = false

    private var backdrop: HeaderBackdrop? {
        if let cached = HeaderAccents.cachedBackdrop(of: coverIDs, covers: covers) { return cached }
        return resolved?.ids.first == coverIDs.first ? resolved : nil
    }

    func body(content: Content) -> some View {
        content
            .headerGradient(usesCoverColors ? backdrop : nil, bleed: bleed)
            .task(id: coverIDs) {
                let loaded = await HeaderAccents.backdrop(of: coverIDs, covers: covers)
                guard !Task.isCancelled else { return }
                resolved = loaded
            }
    }
}

private struct GenreHeader: ViewModifier {
    let genre: String

    @AppStorage(SettingsKey.headerCoverColors, store: AppProfile.defaults) private var usesCoverColors = false

    func body(content: Content) -> some View {
        let backdrop = HeaderBackdrop(ids: [genre], washes: CoverAccent.washes(of: GenreStyle(genre: genre)))
        content.headerGradient(usesCoverColors ? backdrop : nil)
    }
}

struct HeaderBackdrop: Equatable {
    let ids: [String]
    let washes: [Color]
}

struct PlaylistHeaderText: View {
    let title: String
    let details: String
    let accent: Color
    let trackIDs: [String]
    let playback: Playback

    var body: some View {
        let isSource = playback.isPlaying(fromAnyOrderOf: trackIDs)
        DetailHeaderText(title: title) {
            if !details.isEmpty {
                Text(details)
                    .foregroundStyle(.secondary)
                    .detailHeaderMetadata()
            }
        } buttons: {
            PlayShuffleButtons(
                emphasis: .tinted(accent),
                isPlaying: isSource && playback.isPlaying,
                play: { isSource ? playback.togglePlayPause() : PagePlayback.play(trackIDs, with: playback) },
                shuffle: { PagePlayback.shuffle(trackIDs, with: playback) }
            )
            .animation(Motion.quick, value: accent)
            .frame(width: HeaderMetrics.buttonsWidth)
            .disabled(trackIDs.isEmpty)
        }
    }
}

struct DetailHeaderText<Metadata: View, Buttons: View>: View {
    let title: String
    @ViewBuilder let metadata: Metadata
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BandHeadline(title: title)
                .textSelection(.enabled)
            metadata
            buttons
                .padding(.top, Spacing.xl)
        }
    }
}

struct DetailHeaderInsets: ViewModifier {
    var horizontal = Spacing.xl

    static let metadataHeight: CGFloat = 24
    static let top = Spacing.xl
    static let bottom = Spacing.l

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, horizontal)
            .padding(.top, Self.top)
            .padding(.bottom, Self.bottom)
    }
}

struct HeaderAccentState {
    private var coverID: String?
    private var accent: CoverAccent?

    func value(for id: String?, covers: CoverArtCache) -> CoverAccent? {
        if id == coverID, let accent { return accent }
        return HeaderAccents.cached(id, covers: covers)
    }

    mutating func update(_ accent: CoverAccent?, for id: String?) {
        guard id != coverID || accent != self.accent else { return }
        coverID = id
        self.accent = accent
    }
}

enum HeaderAccents {
    private struct Key: Hashable {
        let cache: ObjectIdentifier
        let coverID: String
    }

    private struct WashKey: Hashable {
        let cache: ObjectIdentifier
        let coverIDs: [String]
    }

    private static var known: [Key: CoverAccent] = [:]
    private static var knownWashes: [WashKey: [Color]] = [:]
    private static var pending: [Key: Task<CoverAccent?, Never>] = [:]

    static func color(_ accent: CoverAccent?) -> Color {
        guard case .color(let color, _) = accent else { return .primary }
        let hue = NSColor(color).usingColorSpace(.sRGB)?.hueComponent ?? 0
        return CoverAccent.muddyHues.contains(hue) ? .primary : color
    }

    static func cachedBackdrop(of coverIDs: [String], covers: CoverArtCache) -> HeaderBackdrop? {
        knownWashes[WashKey(cache: ObjectIdentifier(covers), coverIDs: coverIDs)]
            .map { HeaderBackdrop(ids: coverIDs, washes: $0) }
    }

    static func backdrop(of coverIDs: [String], covers: CoverArtCache) async -> HeaderBackdrop {
        HeaderBackdrop(ids: coverIDs, washes: await washes(of: coverIDs, covers: covers))
    }

    private static func washes(of coverIDs: [String], covers: CoverArtCache) async -> [Color] {
        if let known = cachedBackdrop(of: coverIDs, covers: covers) { return known.washes }
        let size: CoverSize = coverIDs.count == 4 ? .grid : .large
        let unique = Set(coverIDs)
        async let leadImage = loadedImage(of: coverIDs.first, covers: covers)
        let images = await withTaskGroup(of: CGImage?.self) { group in
            for id in unique {
                group.addTask { await image(of: id, size: size, covers: covers) }
            }
            var images: [CGImage] = []
            for await image in group {
                if let image { images.append(image) }
            }
            return images
        }
        let lead = await leadImage
        let washes = await CoverAccent.washes(lead: lead, from: images)
        if images.count == unique.count, lead != nil || coverIDs.isEmpty {
            if knownWashes.count >= 256, let oldest = knownWashes.keys.first { knownWashes.removeValue(forKey: oldest) }
            knownWashes[WashKey(cache: ObjectIdentifier(covers), coverIDs: coverIDs)] = washes
        }
        return washes
    }

    private static func loadedImage(of coverID: String?, covers: CoverArtCache) async -> CGImage? {
        guard let coverID else { return nil }
        return await image(of: coverID, size: .large, covers: covers)
    }

    private static func image(of coverID: String, size: CoverSize, covers: CoverArtCache) async -> CGImage? {
        if let cached = covers.cachedImage(id: coverID, size: size) { return cached }
        return try? await covers.image(id: coverID, size: size)
    }

    static func cached(_ id: String?, covers: CoverArtCache) -> CoverAccent? {
        guard let id else { return nil }
        return known[Key(cache: ObjectIdentifier(covers), coverID: id)]
    }

    static func accent(of coverID: String?, covers: CoverArtCache) async -> CoverAccent? {
        guard let coverID else { return nil }
        let key = Key(cache: ObjectIdentifier(covers), coverID: coverID)
        if let accent = known[key] { return accent }
        if let task = pending[key] { return await task.value }
        let task = Task {
            guard let image = await image(of: coverID, size: .large, covers: covers) else { return nil as CoverAccent? }
            return await CoverAccent.extract(from: image)
        }
        pending[key] = task
        let result = await task.value
        pending[key] = nil
        if let result {
            if known.count >= 256, let oldest = known.keys.first { known.removeValue(forKey: oldest) }
            known[key] = result
        }
        return result
    }
}

extension View {
    func detailHeaderMetadata() -> some View {
        font(.title3)
            .lineLimit(1)
            .frame(minHeight: DetailHeaderInsets.metadataHeight)
    }

    func coverHeader(_ coverIDs: [String], covers: CoverArtCache, bleed: CGFloat = 0) -> some View {
        modifier(CoverHeader(coverIDs: coverIDs, covers: covers, bleed: bleed))
    }

    func genreHeader(_ genre: String) -> some View {
        modifier(GenreHeader(genre: genre))
    }

    fileprivate func headerGradient(_ backdrop: HeaderBackdrop?, bleed: CGFloat = 0) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: HeaderMetrics.height)
            .background {
                ZStack {
                    if let backdrop, !backdrop.ids.isEmpty {
                        CoverGrain(washes: backdrop.washes, drift: CoverGrain.drift(for: backdrop.ids))
                            .id(backdrop.ids)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, -bleed)
                .animation(Motion.standard, value: backdrop)
            }
    }

    func collapsible(isShown: Bool, height: CGFloat) -> some View {
        frame(height: height, alignment: .top)
            .offset(y: isShown ? 0 : -height * CollapsibleHeader.drift)
            .opacity(isShown ? 1 : 0)
            .frame(height: isShown ? height : 0, alignment: .top)
            .clipped()
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }
}

enum CollapsibleHeader {
    static let drift: CGFloat = 0.3
    static let motion = Animation.smooth(duration: 0.38)
}
#endif
