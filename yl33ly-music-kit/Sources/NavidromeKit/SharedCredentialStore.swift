import Foundation
import Security
import Synchronization

public struct SharedCredential: Sendable, Codable, Hashable {
    public var baseURL: URL
    public var username: String
    public var password: String
    public var name: String?

    public init(baseURL: URL, username: String, password: String, name: String? = nil) {
        self.baseURL = baseURL
        self.username = username
        self.password = password
        self.name = name
    }

    public var key: CredentialKey { CredentialKey(baseURL: baseURL, username: username) }
}

public protocol SharedCredentialStore: Sendable {
    func credentials() throws -> [SharedCredential]
    func save(_ credential: SharedCredential) throws
    func remove(_ key: CredentialKey) throws
}

public struct KeychainSharedCredentialStore: SharedCredentialStore {
    public let service: String

    public init(service: String) {
        self.service = service
    }

    private var query: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrSynchronizable: true,
            kSecUseDataProtectionKeychain: true,
        ]
    }

    private func query(for key: CredentialKey) -> [CFString: Any] {
        query.merging([kSecAttrAccount: key.account]) { $1 }
    }

    public func credentials() throws -> [SharedCredential] {
        var query = query
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitAll

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            let items = result as? [Data] ?? []
            return items.compactMap { try? JSONDecoder().decode(SharedCredential.self, from: $0) }
        case errSecItemNotFound:
            return []
        default:
            throw KeychainCredentialStore.error(for: status)
        }
    }

    public func save(_ credential: SharedCredential) throws {
        let values: [CFString: Any] = [
            kSecValueData: try JSONEncoder().encode(credential),
            kSecAttrLabel: "httpwav (\(credential.baseURL.host() ?? credential.baseURL.absoluteString))",
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let query = query(for: credential.key)
        var status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(values) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainCredentialStore.error(for: status) }
    }

    public func remove(_ key: CredentialKey) throws {
        let status = SecItemDelete(query(for: key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainCredentialStore.error(for: status)
        }
    }
}

public final class InMemorySharedCredentialStore: SharedCredentialStore {
    private let items = Mutex<[CredentialKey: SharedCredential]>([:])

    public init() {}

    public func credentials() -> [SharedCredential] {
        items.withLock { Array($0.values) }
    }

    public func save(_ credential: SharedCredential) {
        items.withLock { $0[credential.key] = credential }
    }

    public func remove(_ key: CredentialKey) {
        items.withLock { $0[key] = nil }
    }
}
