import AudioEngine
import Foundation
import Testing
@testable import httpwavCore

@Suite("Settings sync")
@MainActor
final class SettingsSyncTests {
    private final class FakeCloud: CloudStore {
        var values: [String: Any] = [:]
        var writes: [String] = []

        func object(forKey key: String) -> Any? { values[key] }

        func set(_ value: Any?, forKey key: String) {
            values[key] = value
            writes.append(key)
        }

        func synchronize() -> Bool { true }
    }

    private static let entries = [
        SettingsSync.Entry(local: "mobileAppearance", cloud: "appearance"),
        SettingsSync.Entry(local: "showsPodium", cloud: "showsPodium"),
    ]

    private let cloud = FakeCloud()
    private let name = "SettingsSyncTests.\(UUID().uuidString)"
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: name))
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: name)
    }

    private func makeSync() -> SettingsSync {
        SettingsSync(cloud: cloud, defaults: defaults, entries: Self.entries)
    }

    @Test("The first device fills iCloud, only with what was set")
    func firstDevice() {
        defaults.set("dark", forKey: "mobileAppearance")
        makeSync().start()
        #expect(cloud.values["appearance"] as? String == "dark")
        #expect(cloud.values["showsPodium"] == nil)
    }

    @Test("A later device takes what is in iCloud and adds what is missing there")
    func laterDevice() {
        cloud.values["appearance"] = "light"
        defaults.set("dark", forKey: "mobileAppearance")
        defaults.set(true, forKey: "showsPodium")
        let sync = makeSync()
        var applied: Set<String> = []
        sync.didApply = { applied = $0 }
        sync.start()
        #expect(defaults.string(forKey: "mobileAppearance") == "light")
        #expect(cloud.values["appearance"] as? String == "light")
        #expect(cloud.values["showsPodium"] as? Bool == true)
        #expect(applied == ["mobileAppearance"])
    }

    @Test("A start takes every newer value from iCloud and sends no old one back")
    func laterDeviceWithSeveralChanges() {
        cloud.values = ["appearance": "dark", "showsPodium": true]
        defaults.set("light", forKey: "mobileAppearance")
        defaults.set(false, forKey: "showsPodium")
        makeSync().start()
        #expect(cloud.writes.isEmpty)
        #expect(cloud.values["appearance"] as? String == "dark")
        #expect(cloud.values["showsPodium"] as? Bool == true)
        #expect(defaults.string(forKey: "mobileAppearance") == "dark")
        #expect(defaults.bool(forKey: "showsPodium"))
    }

    @Test("A change here goes to iCloud once")
    func localChange() {
        let sync = makeSync()
        sync.start()
        defaults.set("dark", forKey: "mobileAppearance")
        sync.localDidChange()
        sync.localDidChange()
        #expect(cloud.values["appearance"] as? String == "dark")
        #expect(cloud.writes == ["appearance"])
    }

    @Test("A change from another device is taken over and not sent back")
    func cloudChange() {
        let sync = makeSync()
        sync.start()
        cloud.values["appearance"] = "dark"
        sync.cloudDidChange(keys: ["appearance"], reason: NSUbiquitousKeyValueStoreServerChange)
        sync.localDidChange()
        #expect(defaults.string(forKey: "mobileAppearance") == "dark")
        #expect(cloud.writes.isEmpty)
    }

    @Test("Changes to different settings on two devices both survive")
    func changesToDifferentSettings() {
        let sync = makeSync()
        sync.start()
        defaults.set(true, forKey: "showsPodium")
        cloud.values["appearance"] = "dark"
        sync.cloudDidChange(keys: ["appearance"], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: "mobileAppearance") == "dark")
        #expect(cloud.values["showsPodium"] as? Bool == true)
    }

    @Test("When both devices change one setting, the value iCloud settled on wins")
    func changesToOneSetting() {
        let sync = makeSync()
        sync.start()
        defaults.set("light", forKey: "mobileAppearance")
        cloud.values["appearance"] = "dark"
        sync.cloudDidChange(keys: ["appearance"], reason: NSUbiquitousKeyValueStoreServerChange)
        sync.localDidChange()
        #expect(defaults.string(forKey: "mobileAppearance") == "dark")
        #expect(cloud.values["appearance"] as? String == "dark")
    }

    @Test("The first download replaces what was written before it arrived")
    func lateFirstDownload() {
        defaults.set("light", forKey: "mobileAppearance")
        let sync = makeSync()
        sync.start()
        cloud.values["appearance"] = "dark"
        sync.cloudDidChange(keys: ["appearance"], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        #expect(defaults.string(forKey: "mobileAppearance") == "dark")
    }

    @Test("Another iCloud account brings its settings and gets the missing ones")
    func accountChange() {
        defaults.set("light", forKey: "mobileAppearance")
        defaults.set(true, forKey: "showsPodium")
        let sync = makeSync()
        sync.start()
        cloud.values = ["appearance": "dark"]
        sync.cloudDidChange(keys: [], reason: NSUbiquitousKeyValueStoreAccountChange)
        #expect(defaults.string(forKey: "mobileAppearance") == "dark")
        #expect(cloud.values["showsPodium"] as? Bool == true)
    }

    @Test("Turned off, nothing moves; turned on again, iCloud wins")
    func turnedOff() {
        let sync = makeSync()
        sync.start()
        sync.isOn = false
        defaults.set("light", forKey: "mobileAppearance")
        sync.localDidChange()
        #expect(cloud.values["appearance"] == nil)
        cloud.values["appearance"] = "dark"
        sync.cloudDidChange(keys: ["appearance"], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: "mobileAppearance") == "light")
        #expect(!makeSync().isOn)
        sync.isOn = true
        #expect(defaults.string(forKey: "mobileAppearance") == "dark")
    }

    @Test("A development profile keeps apart from the app's own settings")
    func profile() {
        cloud.values["appearance"] = "dark"
        defaults.set("light", forKey: "mobileAppearance")
        SettingsSync(cloud: cloud, defaults: defaults, profile: "test", entries: Self.entries).start()
        #expect(defaults.string(forKey: "mobileAppearance") == "light")
        #expect(cloud.values["test.appearance"] as? String == "light")
        #expect(cloud.values["appearance"] as? String == "dark")
    }

    @Test("What belongs to the device stays on it")
    func deviceSettings() {
        let synced = Set(SettingsSync.entries.map(\.local))
        let kept: Set = [
            SettingsKey.volume, SettingsKey.streamingQuality, SettingsKey.streamingQualityCellular, SettingsKey.resumePoint,
            SettingsKey.keptOffline, SettingsKey.accounts, SettingsKey.activeAccount, SettingsKey.sharesUsageData,
            SettingsKey.syncsSettings, SettingsKey.sharesSignIns, SettingsKey.sharedAccounts,
        ]
        #expect(synced.isDisjoint(with: kept))
        #expect(Set(SettingsSync.entries.map(\.cloud)).count == SettingsSync.entries.count)
    }
}
