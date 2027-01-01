import Foundation
import Observation
import OSLog

public protocol CloudStore: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
    @discardableResult func synchronize() -> Bool
}

extension NSUbiquitousKeyValueStore: CloudStore {}

@Observable
public final class SettingsSync {
    struct Entry {
        var local: String
        var cloud: String
    }

    private static let log = Logger(subsystem: AppProfile.bundleID, category: "SettingsSync")

    public var isAvailable: Bool { cloud != nil }

    public var isOn: Bool {
        didSet {
            guard isOn != oldValue else { return }
            defaults.set(isOn, forKey: SettingsKey.syncsSettings)
            if isOn { start() } else { stop() }
        }
    }

    @ObservationIgnored var didApply: (Set<String>) -> Void = { _ in }

    @ObservationIgnored private let cloud: (any CloudStore)?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let entries: [Entry]
    @ObservationIgnored private var known: [String: NSObject] = [:]
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var isApplying = false

    init(
        cloud: (any CloudStore)?, defaults: UserDefaults, profile: String? = AppProfile.name,
        entries: [Entry] = SettingsSync.entries
    ) {
        self.cloud = cloud
        self.defaults = defaults
        self.entries = profile.map { name in
            entries.map { Entry(local: $0.local, cloud: "\(name).\($0.cloud)") }
        } ?? entries
        isOn = defaults.object(forKey: SettingsKey.syncsSettings) as? Bool ?? true
    }

    func start() {
        guard let cloud, isOn, observers.isEmpty else { return }
        observers = [
            NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: defaults, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.localDidChange() }
            },
            NotificationCenter.default.addObserver(
                forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main
            ) { [weak self] notification in
                let reason = notification.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
                let keys = notification.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String] ?? []
                MainActor.assumeIsolated { self?.cloudDidChange(keys: Set(keys), reason: reason) }
            },
        ]
        cloud.synchronize()
        reconcile()
    }

    private func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        known = [:]
    }

    // MARK: - Changes

    private func reconcile() {
        apply(entries)
        for entry in entries where cloud?.object(forKey: entry.cloud) == nil {
            guard let value = value(of: entry) else { continue }
            known[entry.local] = value
            cloud?.set(value, forKey: entry.cloud)
        }
    }

    func localDidChange(except keys: Set<String> = []) {
        guard !observers.isEmpty, !isApplying else { return }
        for entry in entries where !keys.contains(entry.cloud) {
            guard let value = value(of: entry), value != known[entry.local] else { continue }
            known[entry.local] = value
            cloud?.set(value, forKey: entry.cloud)
        }
    }

    func cloudDidChange(keys: Set<String>, reason: Int?) {
        guard !observers.isEmpty else { return }
        switch reason {
        case NSUbiquitousKeyValueStoreQuotaViolationChange:
            Self.log.error("The settings don't fit into iCloud")
        case NSUbiquitousKeyValueStoreAccountChange:
            Self.log.info("The iCloud account changed")
            reconcile()
        default:
            localDidChange(except: keys)
            apply(entries.filter { keys.contains($0.cloud) })
        }
    }

    private func apply(_ entries: [Entry]) {
        var applied: Set<String> = []
        isApplying = true
        for entry in entries {
            guard let value = cloud?.object(forKey: entry.cloud) as? NSObject else { continue }
            known[entry.local] = value
            guard value != self.value(of: entry) else { continue }
            defaults.set(value, forKey: entry.local)
            applied.insert(entry.local)
        }
        isApplying = false
        guard !applied.isEmpty else { return }
        Self.log.info("Took \(applied.count) settings from iCloud")
        didApply(applied)
    }

    private func value(of entry: Entry) -> NSObject? {
        defaults.object(forKey: entry.local) as? NSObject
    }
}

extension SettingsSync {
    static let entries = shared + own

    private static let shared = [
        SettingsKey.playButtonTint, SettingsKey.showsPodium, SettingsKey.showsPlaylistSummaries, SettingsKey.equalizer,
    ].map { Entry(local: $0, cloud: $0) }

    #if os(iOS)
    private static let own = [
        Entry(local: SettingsKey.mobileAppearance, cloud: "appearance"),
        Entry(local: SettingsKey.mobileHomeSections, cloud: "homeSections"),
    ] + [
        SettingsKey.mobileTabs, SettingsKey.mobileStillArtwork, SettingsKey.mobileCompactHeaders,
        SettingsKey.headerCoverColors, SettingsKey.showsFavoriteFilters,
    ].map { Entry(local: $0, cloud: "mobile.\($0)") }
    #else
    private static let own = [
        Entry(local: SettingsKey.appearance, cloud: "appearance"),
        Entry(local: SettingsKey.homeSections, cloud: "homeSections"),
    ] + [
        SettingsKey.pureBlack, SettingsKey.toolbarCoverColors, SettingsKey.toolbarShowsTimes, SettingsKey.showPlaylistHeader,
        SettingsKey.headerCoverColors, SettingsKey.showFeaturedOnlyArtists,
    ].map { Entry(local: $0, cloud: "mac.\($0)") }
    #endif
}
