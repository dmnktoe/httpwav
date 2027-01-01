import Foundation
import LibraryStore
import NavidromeKit
import SwiftData
import Testing
@testable import httpwavCore

@Suite("Downloads kept offline", .timeLimit(.minutes(1)))
@MainActor
struct KeptDownloadsTests {
    @Test("Removing one song of a kept album leaves its other songs downloaded after the next sync")
    func removingOneSong() async throws {
        let root = URL.temporaryDirectory.appending(path: "KeptDownloadsTests.\(UUID().uuidString)")
        let name = "KeptDownloadsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: root)
        }
        let configuration = ServerConfiguration(
            baseURL: try #require(URL(string: "http://127.0.0.1:9")), username: "anna", password: "secret"
        )
        let client = SubsonicClient(configuration: configuration)
        let library = try Library(location: LibraryLocation(configuration: configuration, root: root))

        let songs = ["a1": "album", "a2": "album", "a3": "album", "b1": "other", "last": "single"]
        let context = ModelContext(library.container)
        for (id, albumID) in songs {
            let track = LibraryTrack(id: id)
            track.albumID = albumID
            track.suffix = "mp3"
            context.insert(track)
        }
        for albumID in Set(songs.values) { context.insert(LibraryAlbum(id: albumID)) }
        try context.save()

        let directory = DownloadStore.directory(for: library.location)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for id in songs.keys { try Data("song".utf8).write(to: directory.appending(path: "\(id).mp3")) }
        let key = "\(SettingsKey.keptOffline).\(library.location.serverID)"
        defaults.set(["albums": ["album", "other"], "songs": ["a1", "a2", "a3", "b1"]], forKey: key)

        let content = LibraryContent(library: library, client: client, defaults: defaults)
        await content.reload()
        let downloads = DownloadsModel(
            library: library, client: client, content: content,
            smartPlaylists: SmartPlaylists(location: library.location, content: content), defaults: defaults
        )
        #expect(downloads.downloadedIDs == Set(songs.keys))

        downloads.remove(trackIDs: ["a1"])
        #expect(downloads.keptAlbumIDs == ["other"])
        downloads.libraryDidSync()
        downloads.remove(trackIDs: ["last"])
        while downloads.isDownloaded("last") { try await Task.sleep(for: .milliseconds(5)) }

        #expect(downloads.downloadedIDs == ["a2", "a3", "b1"])
        await downloads.shutdown()
    }
}
