import Foundation
import NavidromeKit
import Security

public enum CloudAccess {
    public static let settings: (any CloudStore)? = {
        guard isAllowed(by: "com.apple.developer.ubiquity-kvstore-identifier") else { return nil }
        return NSUbiquitousKeyValueStore.default
    }()

    public static let signIns: (any SharedCredentialStore)? = {
        guard isAllowed(by: "com.apple.application-identifier") else { return nil }
        return KeychainSharedCredentialStore(service: "\(AppProfile.keychainService).shared")
    }()

    private static func isAllowed(by entitlement: String) -> Bool {
        guard AppProfile.prefill == nil else { return false }
        #if os(macOS)
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        return SecTaskCopyValueForEntitlement(task, entitlement as CFString, nil) != nil
        #else
        return true
        #endif
    }
}
