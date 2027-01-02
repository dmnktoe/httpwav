import Foundation
import LibraryStore
import NavidromeKit
import Testing
@testable import httpwavCore

@Suite("Revisions of the library")
@MainActor
struct LibraryRevisionTests {
    @Test("Two accounts never share a revision, so lists kept for one don't show for the other")
    func accountsDiffer() async throws {
        let root = URL.temporaryDirectory.appending(path: "LibraryRevisionTests.\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        var revisions: [Int] = []
        for username in ["anna", "bert"] {
            let configuration = ServerConfiguration(
                baseURL: try #require(URL(string: "https://music.example.com")), username: username, password: "secret"
            )
            let library = try Library(location: LibraryLocation(configuration: configuration, root: root))
            let content = LibraryContent(library: library, client: SubsonicClient(configuration: configuration))
            await content.reload()
            #expect(content.isLoaded)
            revisions.append(content.revision)
        }
        #expect(Set(revisions).count == 2)
    }
}
