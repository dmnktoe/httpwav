#if os(watchOS)
import AVFAudio
import Foundation
import MediaPlayer
import Observation
import UIKit
import WatchLink

@Observable
final class WatchLocalPlayer {
    private(set) var player = WatchPlayer.idle
    private(set) var collection: WatchCollection?

    @ObservationIgnored var onChange: () -> Void = {}
    @ObservationIgnored var onPlay: (String, Date) -> Void = { _, _ in }
    @ObservationIgnored private var listen: WatchListen?
    @ObservationIgnored private var order: WatchPlayOrder?
    @ObservationIgnored private var stored: (String) -> URL? = { _ in nil }
    @ObservationIgnored private var loadSong: (String) async -> URL? = { _ in nil }
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private var audio: AVAudioPlayer?
    @ObservationIgnored private var delegate: FinishObserver?
    @ObservationIgnored private var start: Task<Void, Never>?
    @ObservationIgnored private var center: WatchNowPlayingCenter?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var isSessionActive = false
    @ObservationIgnored private var resumesAfterInterruption = false
    @ObservationIgnored private var artwork: (cover: String, image: UIImage)?

    var hasItem: Bool { player.item != nil }

    var queue: WatchQueue {
        guard let order else { return WatchQueue() }
        return WatchQueue(
            current: order.current, upcoming: Array(order.upcoming.prefix(WatchQueue.limit)), total: order.upcoming.count
        )
    }

    // MARK: - Commands

    func play(
        _ collection: WatchCollection, order: WatchPlayOrder, stored: @escaping (String) -> URL?,
        load: @escaping (String) async -> URL?
    ) {
        self.collection = collection
        self.order = order
        self.stored = stored
        loadSong = load
        failures = 0
        self.load(plays: true)
    }

    func perform(_ request: WatchRequest) {
        switch request {
        case .togglePlayPause:
            if player.isPlaying { pause() } else { resume() }
        case .next:
            guard order?.skip() == true else { return }
            load(plays: player.isPlaying)
        case .previous:
            if (audio?.currentTime ?? 0) <= Self.restartThreshold { order?.goBack() }
            load(plays: player.isPlaying)
        case .jump(let entryID):
            guard order?.jump(to: entryID) == true else { return }
            load(plays: true)
        case .setShuffled(let isShuffled):
            var generator = SystemRandomNumberGenerator()
            order?.setShuffled(isShuffled, using: &generator)
            report()
        case .setRepeatMode(let mode):
            order?.repeatMode = mode
            report()
        case .setFavorite(let trackID, let isStarred):
            order?.setStarred(isStarred, trackID: trackID)
            report()
        case .refresh, .play, .playStation, .tracks, .queue, .cover, .songs, .signIn:
            break
        }
    }

    func stop() {
        guard order != nil else { return }
        count(isPlaying: false)
        listen = nil
        start?.cancel()
        audio?.stop()
        audio = nil
        order = nil
        collection = nil
        isSessionActive = false
        resumesAfterInterruption = false
        center?.unregister()
        center = nil
        player = .idle
        onChange()
        Task { await Self.deactivate() }
    }

    func show(_ image: UIImage, cover: String) {
        artwork = (cover, image)
        updateCenter()
    }

    // MARK: - Playback

    private func resume() {
        resumesAfterInterruption = false
        guard audio != nil else {
            load(plays: true)
            return
        }
        startAudio()
    }

    private func pause() {
        start?.cancel()
        audio?.pause()
        report(.paused)
    }

    private func load(plays: Bool) {
        guard let track = order?.current.track else { return }
        count(isPlaying: false)
        listen = nil
        start?.cancel()
        audio?.stop()
        audio = nil
        if let file = stored(track.id), open(file) {
            begin(plays: plays)
            return
        }
        report(plays ? .loading : .paused)
        start = Task {
            let file = await loadSong(track.id)
            guard !Task.isCancelled else { return }
            if let file, open(file) {
                begin(plays: plays)
            } else if skipFailed(track.id) {
                load(plays: plays)
            } else {
                WatchHaptics.failure()
                stop()
            }
        }
    }

    private func skipFailed(_ trackID: String) -> Bool {
        failures += 1
        guard let entries = order?.entries, failures <= entries.count else { return false }
        if failures < Self.failureLimit { return order?.skip() == true }
        return order?.skip(where: { stored($0.id) != nil && $0.id != trackID }) == true
    }

    private func open(_ file: URL) -> Bool {
        guard let loaded = try? AVAudioPlayer(contentsOf: file) else { return false }
        let delegate = FinishObserver { [weak self] in self?.finish($0) }
        loaded.delegate = delegate
        self.delegate = delegate
        audio = loaded
        return true
    }

    private func begin(plays: Bool) {
        guard let track = order?.current.track else { return }
        failures = 0
        listen = WatchListen(trackID: track.id, duration: TimeInterval(track.duration))
        if plays { startAudio() } else { report(.paused) }
        guard let next = order?.upcoming.first?.track.id, stored(next) == nil else { return }
        let loadSong = loadSong
        Task { _ = await loadSong(next) }
    }

    private func count(isPlaying: Bool) {
        guard let trackID = listen?.trackID, let date = listen?.update(isPlaying: isPlaying, at: Date()) else { return }
        onPlay(trackID, date)
    }

    private func startAudio() {
        guard let audio else { return }
        observe()
        start?.cancel()
        if isSessionActive, audio.play() {
            report(.playing)
            return
        }
        report(.loading)
        start = Task {
            let isActive = await Self.activate()
            guard !Task.isCancelled, audio === self.audio else { return }
            isSessionActive = isActive
            guard isActive, audio.play() else {
                WatchHaptics.failure()
                report(.paused)
                return
            }
            report(.playing)
        }
    }

    private func finish(_ finished: ObjectIdentifier) {
        guard let audio, ObjectIdentifier(audio) == finished else { return }
        guard order?.finishTrack() == true else {
            stop()
            return
        }
        load(plays: true)
    }

    private func report(_ status: WatchPlayer.Status? = nil) {
        guard let order else { return }
        let track = order.current.track
        let status = status ?? player.status
        let duration = audio?.duration ?? 0
        count(isPlaying: status == .playing)
        player = WatchPlayer(
            item: WatchNowPlaying(
                id: track.id, title: track.title, subtitle: track.artist,
                duration: duration > 0 ? duration : TimeInterval(track.duration), cover: track.cover, isStarred: track.isStarred
            ),
            status: status,
            position: WatchPosition(seconds: audio?.currentTime ?? 0, date: Date(), rate: status == .playing ? 1 : 0),
            isShuffled: order.isShuffled, repeatMode: order.repeatMode, canGoBack: true, canSkip: order.canSkip,
            upcomingCount: order.upcoming.count
        )
        updateCenter()
        onChange()
    }

    private func updateCenter() {
        guard hasItem else { return }
        let center = center ?? WatchNowPlayingCenter { [weak self] in self?.run($0) }
        self.center = center
        center.update(player, artwork: artwork?.cover == player.item?.cover ? artwork?.image : nil)
    }

    private func run(_ command: WatchNowPlayingCenter.Command) {
        switch command {
        case .play: if !player.isPlaying { resume() }
        case .pause: if player.isPlaying { pause() }
        case .toggle: perform(.togglePlayPause)
        case .next: perform(.next)
        case .previous: perform(.previous)
        case .seek(let seconds):
            audio?.currentTime = seconds
            report()
        }
    }

    // MARK: - Audio session

    @concurrent
    private nonisolated static func activate() async -> Bool {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, policy: .longFormAudio, options: [])
            return try await session.activate(options: [])
        } catch {
            return false
        }
    }

    @concurrent
    private nonisolated static func deactivate() async {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private nonisolated enum Signal: Sendable {
        case interrupted
        case ended(shouldResume: Bool)
        case outputLost
    }

    private func observe() {
        guard observers.isEmpty else { return }
        observers = Self.observe { [weak self] in self?.handle($0) }
    }

    private nonisolated static func observe(
        _ handler: @escaping @MainActor @Sendable (Signal) -> Void
    ) -> [any NSObjectProtocol] {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()
        return [
            center.addObserver(
                forName: AVAudioSession.didBecomeInactiveNotification, object: session, queue: nil
            ) { notification in
                guard Self.isSystemInterruption(notification.userInfo) else { return }
                Task { @MainActor in handler(.interrupted) }
            },
            center.addObserver(
                forName: AVAudioSession.resumptionRecommendationNotification, object: session, queue: nil
            ) { notification in
                guard let shouldResume = Self.resumptionRecommendation(notification.userInfo) else { return }
                Task { @MainActor in handler(.ended(shouldResume: shouldResume)) }
            },
            center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: nil) { notification in
                guard let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                      AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
                Task { @MainActor in handler(.outputLost) }
            },
        ]
    }

    private nonisolated static func isSystemInterruption(_ userInfo: [AnyHashable: Any]?) -> Bool {
        guard let context = userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
        else { return false }
        switch context.source {
        case .system: return true
        case .app: return false
        @unknown default: return false
        }
    }

    private nonisolated static func resumptionRecommendation(_ userInfo: [AnyHashable: Any]?) -> Bool? {
        guard let context = userInfo?[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext
        else { return nil }
        switch context.recommendation {
        case .shouldResume: return true
        case .shouldNotResume: return false
        @unknown default: return false
        }
    }

    private func handle(_ signal: Signal) {
        switch signal {
        case .interrupted:
            isSessionActive = false
            guard player.isPlaying else { return }
            pause()
            resumesAfterInterruption = true
        case .ended(let shouldResume):
            let resumes = resumesAfterInterruption && shouldResume
            resumesAfterInterruption = false
            if resumes, !player.isPlaying { resume() }
        case .outputLost:
            if player.isPlaying { pause() }
        }
    }

    private static let failureLimit = 3
    private static let restartThreshold: TimeInterval = 3
}

private nonisolated final class FinishObserver: NSObject, AVAudioPlayerDelegate, Sendable {
    private let onFinish: @MainActor @Sendable (ObjectIdentifier) -> Void

    init(onFinish: @escaping @MainActor @Sendable (ObjectIdentifier) -> Void) {
        self.onFinish = onFinish
        super.init()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let (onFinish, finished) = (onFinish, ObjectIdentifier(player))
        Task { @MainActor in onFinish(finished) }
    }
}
#endif
