import Foundation
import NavidromeKit
import Testing
@testable import yl33lyMusicCore

@Suite("Shared sign-ins")
@MainActor
final class SharedSignInsTests {
    private struct BrokenStore: SharedCredentialStore {
        func credentials() throws -> [SharedCredential] { [] }
        func save(_ credential: SharedCredential) throws { throw CredentialStoreError.locked }
        func remove(_ key: CredentialKey) throws { throw CredentialStoreError.locked }
    }

    @MainActor
    private final class Device {
        let name = "SharedSignInsTests.\(UUID().uuidString)"
        let defaults: UserDefaults
        let credentials = InMemoryCredentialStore()
        let signIns: SharedSignIns

        init(store: any SharedCredentialStore) throws {
            defaults = try #require(UserDefaults(suiteName: name))
            signIns = SharedSignIns(store: store, defaults: defaults)
        }

        deinit {
            UserDefaults.standard.removePersistentDomain(forName: name)
        }
    }

    private let store = InMemorySharedCredentialStore()
    private let anna = Account(baseURL: URL(string: "https://music.example.com")!, username: "anna")
    private let bert = Account(baseURL: URL(string: "https://music.example.com")!, username: "bert")

    @Test("A sign-in is offered on the other device until it signs in")
    func offer() throws {
        let (first, second) = (try Device(store: store), try Device(store: store))
        first.signIns.share(anna, password: "secret", name: "Home")
        second.signIns.updateOffers(signedIn: [])
        #expect(second.signIns.offers.map(\.account) == [anna])
        #expect(second.signIns.offers.first?.title == "Home")
        #expect(second.signIns.credential(for: anna)?.password == "secret")
        second.signIns.updateOffers(signedIn: [anna])
        #expect(second.signIns.offers.isEmpty)
    }

    @Test("Signing out keeps the sign-in for the other devices")
    func signOut() throws {
        let (first, second) = (try Device(store: store), try Device(store: store))
        first.signIns.share(anna, password: "secret", name: nil)
        second.signIns.signedOut(anna)
        first.signIns.signedOut(anna)
        #expect(store.credentials().count == 1)
    }

    @Test("Servers from before the update are shared, those already there stay as they are")
    func firstStart() throws {
        let device = try Device(store: store)
        store.save(SharedCredential(baseURL: anna.baseURL, username: "anna", password: "newer"))
        device.credentials.setPassword("older", for: anna.credentialKey)
        device.credentials.setPassword("bert's", for: bert.credentialKey)
        device.signIns.shareStored(AccountList(accounts: [anna, bert], names: [bert: "Bert"]), from: device.credentials)
        #expect(device.signIns.credential(for: anna)?.password == "newer")
        #expect(device.signIns.credential(for: bert)?.password == "bert's")
        #expect(device.signIns.credential(for: bert)?.name == "Bert")
    }

    @Test("A sign-in removed elsewhere isn't shared again")
    func forgotten() throws {
        let (first, second) = (try Device(store: store), try Device(store: store))
        let list = AccountList(accounts: [anna])
        first.credentials.setPassword("secret", for: anna.credentialKey)
        first.signIns.shareStored(list, from: first.credentials)
        try second.signIns.forget(anna)
        first.signIns.shareStored(list, from: first.credentials)
        #expect(store.credentials().isEmpty)
    }

    @Test("Servers added on two devices at once are both kept")
    func simultaneous() throws {
        let (first, second) = (try Device(store: store), try Device(store: store))
        first.signIns.share(anna, password: "a", name: nil)
        second.signIns.share(bert, password: "b", name: nil)
        #expect(Set(store.credentials().map(\.username)) == ["anna", "bert"])
    }

    @Test("Turning it off removes this device's servers from iCloud and offers nothing")
    func turnOff() throws {
        let device = try Device(store: store)
        device.credentials.setPassword("secret", for: anna.credentialKey)
        device.signIns.share(anna, password: "secret", name: nil)
        store.save(SharedCredential(baseURL: bert.baseURL, username: "bert", password: "b"))
        device.signIns.turnOff(removing: [anna])
        device.signIns.updateOffers(signedIn: [anna])
        #expect(store.credentials().map(\.username) == ["bert"])
        #expect(device.signIns.offers.isEmpty)
        #expect(device.signIns.credential(for: bert) == nil)
        #expect(device.credentials.password(for: anna.credentialKey) == "secret")

        device.signIns.share(anna, password: "secret", name: nil)
        #expect(store.credentials().count == 1)

        device.signIns.turnOn(sharing: AccountList(accounts: [anna]), from: device.credentials)
        #expect(store.credentials().count == 2)
        #expect(device.signIns.offers.map(\.account) == [bert])
    }

    @Test("It stays on when iCloud Keychain refuses the removal")
    func failedRemoval() throws {
        let device = try Device(store: BrokenStore())
        device.signIns.turnOff(removing: [anna])
        #expect(device.signIns.isOn)
        #expect(device.signIns.couldNotTurnOff)
    }

    @Test("A sign-in that couldn't be shared is tried again at the next start")
    func failedSharing() throws {
        let device = try Device(store: BrokenStore())
        device.signIns.share(anna, password: "secret", name: nil)
        #expect(device.defaults.data(forKey: SettingsKey.sharedAccounts) == nil)
    }

    @Test("The setup offers a shared sign-in and signing out keeps it")
    func appStart() async throws {
        let device = try Device(store: store)
        store.save(SharedCredential(baseURL: anna.baseURL, username: "anna", password: "secret"))
        let app = AppModel(
            credentials: device.credentials, defaults: device.defaults, cloudSettings: nil, cloudSignIns: store
        )
        await app.start()
        #expect(app.stage == .needsSetup)
        #expect(app.sharedSignIns.offers.map(\.account) == [anna])
        let offer = try #require(app.sharedSignIns.offers.first)
        try app.forget(offer)
        #expect(app.sharedSignIns.offers.isEmpty)
        await #expect(throws: AppModel.SignInError.offerGone) { try await app.signIn(with: offer) }
    }
}
