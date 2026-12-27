import Foundation
import NavidromeKit
import Observation
import OSLog

@Observable
public final class SharedSignIns {
    public nonisolated struct Offer: Identifiable, Hashable, Sendable {
        public let account: Account
        public let name: String?

        public var id: Account { account }
        public var title: String { name ?? account.displayName }
    }

    private static let log = Logger(subsystem: AppProfile.bundleID, category: "SharedSignIns")

    public var isAvailable: Bool { store != nil }
    public private(set) var isOn: Bool
    public private(set) var offers: [Offer] = []
    public private(set) var couldNotTurnOff = false

    @ObservationIgnored private let store: (any SharedCredentialStore)?
    @ObservationIgnored private let defaults: UserDefaults

    init(store: (any SharedCredentialStore)?, defaults: UserDefaults) {
        self.store = store
        self.defaults = defaults
        isOn = defaults.object(forKey: SettingsKey.sharesSignIns) as? Bool ?? true
    }

    private var active: (any SharedCredentialStore)? { isOn ? store : nil }

    private var shared: Set<Account> {
        get {
            defaults.data(forKey: SettingsKey.sharedAccounts)
                .flatMap { try? JSONDecoder().decode(Set<Account>.self, from: $0) } ?? []
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: SettingsKey.sharedAccounts)
        }
    }

    // MARK: - Offers

    func updateOffers(signedIn accounts: [Account]) {
        guard let active else {
            if !offers.isEmpty { offers = [] }
            return
        }
        do {
            let found = try active.credentials()
                .map { Offer(account: Account(baseURL: $0.baseURL, username: $0.username), name: $0.name) }
                .filter { !accounts.contains($0.account) }
                .sorted { ($0.title, $0.account.username) < ($1.title, $1.account.username) }
            if found != offers { offers = found }
        } catch {
            Self.log.error("Shared sign-ins not readable: \(String(describing: error), privacy: .public)")
        }
    }

    func credential(for account: Account) -> SharedCredential? {
        try? active?.credentials().first { $0.key == account.credentialKey }
    }

    // MARK: - Sharing

    func share(_ account: Account, password: String, name: String?) {
        guard let active else { return }
        let credential = SharedCredential(
            baseURL: account.baseURL, username: account.username, password: password, name: name
        )
        do {
            try active.save(credential)
            shared.insert(account)
        } catch {
            Self.log.error("Sign-in not shared: \(String(describing: error), privacy: .public)")
        }
    }

    func shareStored(_ list: AccountList, from credentials: any CredentialStore) {
        let missing = list.accounts.filter { !shared.contains($0) }
        guard let active, !missing.isEmpty, let existing = try? active.credentials() else { return }
        for account in missing {
            if existing.contains(where: { $0.key == account.credentialKey }) {
                shared.insert(account)
            } else if let password = try? credentials.password(for: account.credentialKey) {
                share(account, password: password, name: list.names[account])
            }
        }
    }

    func signedOut(_ account: Account) {
        guard shared.contains(account) else { return }
        shared.remove(account)
    }

    func forget(_ account: Account) throws {
        try store?.remove(account.credentialKey)
        signedOut(account)
        offers.removeAll { $0.account == account }
    }

    func turnOn(sharing list: AccountList, from credentials: any CredentialStore) {
        guard !isOn else { return }
        isOn = true
        defaults.set(true, forKey: SettingsKey.sharesSignIns)
        shareStored(list, from: credentials)
        updateOffers(signedIn: list.accounts)
    }

    func turnOff(removing accounts: [Account]) {
        guard isOn else { return }
        couldNotTurnOff = false
        do {
            for account in accounts { try forget(account) }
        } catch {
            couldNotTurnOff = true
            Self.log.error("Shared sign-ins not removed: \(String(describing: error), privacy: .public)")
            return
        }
        isOn = false
        defaults.set(false, forKey: SettingsKey.sharesSignIns)
        offers = []
    }
}
