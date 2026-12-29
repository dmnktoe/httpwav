#if os(watchOS)
import Foundation
import NavidromeKit
import WatchLink

struct WatchSignInStore {
    struct Entry {
        var signIn: WatchSignIn
        var isOwn: Bool
    }

    private struct Stored: Codable {
        var baseURL: URL
        var username: String
        var name: String
        var isOwn: Bool

        var key: CredentialKey { CredentialKey(baseURL: baseURL, username: username) }
    }

    let defaults: UserDefaults
    private let credentials = KeychainCredentialStore(service: Bundle.main.bundleIdentifier ?? "httpwav")

    func load() -> Entry? {
        guard let stored, let password = try? credentials.password(for: stored.key) else { return nil }
        return Entry(
            signIn: WatchSignIn(baseURL: stored.baseURL, username: stored.username, password: password, name: stored.name),
            isOwn: stored.isOwn
        )
    }

    func save(_ entry: Entry) throws {
        let signIn = entry.signIn
        let new = Stored(baseURL: signIn.baseURL, username: signIn.username, name: signIn.name, isOwn: entry.isOwn)
        if stored?.key != new.key { remove() }
        try credentials.setPassword(signIn.password, for: new.key)
        defaults.set(try JSONEncoder().encode(new), forKey: Self.key)
    }

    func remove() {
        guard let stored else { return }
        try? credentials.removePassword(for: stored.key)
        defaults.removeObject(forKey: Self.key)
    }

    private var stored: Stored? {
        defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
    }

    private static let key = "watchSignIn"
}
#endif
