import Foundation
import LibraryStore
import NavidromeKit
import Testing
@testable import httpwavCore

@Suite("Radio and interruptions")
@MainActor
struct RadioInterruptionTests {
    private let root = URL.temporaryDirectory.appending(path: "RadioInterruptionTests.\(UUID().uuidString)")

    private func withRadio(_ body: (Playback, RadioPlayer) throws -> Void) throws {
        let name = "RadioInterruptionTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let configuration = ServerConfiguration(
            baseURL: try #require(URL(string: "http://127.0.0.1:9")), username: "anna", password: "secret"
        )
        let client = SubsonicClient(configuration: configuration)
        let library = try Library(location: LibraryLocation(configuration: configuration, root: root))
        let playback = Playback(
            client: client, library: library, content: LibraryContent(library: library, client: client, defaults: defaults),
            covers: CoverArtCache(client: client, location: library.location), defaults: defaults
        )
        let radio = RadioPlayer(client: client, playback: playback)
        defer {
            playback.shutdown()
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: root)
        }
        let station = try JSONDecoder().decode(InternetRadioStation.self, from: Data("""
        {"id": "a", "name": "A", "streamUrl": "http://127.0.0.1:9/a"}
        """.utf8))
        radio.play(station)
        try body(playback, radio)
    }

    @Test("A station that a call interrupts goes on afterwards")
    func resumes() throws {
        try withRadio { playback, radio in
            #expect(radio.isPlaying)
            playback.beginInterruption()
            #expect(radio.status == .paused)
            playback.endInterruption(shouldResume: true)
            #expect(radio.isPlaying)
            #expect(radio.station?.id == "a")
        }
    }

    @Test("A station paused by hand stays paused after a call, as does one the system advises against")
    func staysPaused() throws {
        try withRadio { playback, radio in
            radio.pause()
            playback.beginInterruption()
            playback.endInterruption(shouldResume: true)
            #expect(radio.status == .paused)

            radio.resume()
            playback.beginInterruption()
            playback.endInterruption(shouldResume: false)
            #expect(radio.status == .paused)
        }
    }
}
