import Foundation

// MARK: - AccountStore
//
// Single facade for "signed-in account" state. The Keychain holds the
// sensitive user ID (P3 wires the real KeychainStore underneath). For
// now this is a thin singleton that mirrors AppStorage so callers don't
// have to think about where the data lives.

final class AccountStore {

    static let shared = AccountStore()

    private init() {}

    /// Persist the Sign-in-with-Apple stable user ID.
    /// P3 will route this through Keychain; for now writes to UserDefaults
    /// under the same AppStorage key so the @AppStorage observers fire.
    func setUserID(_ id: String) {
        UserDefaults.standard.set(id, forKey: AppStorageKey.signedInUserID)
        KeychainStore.shared.set(.signedInUserID, value: id)
    }

    /// Read the user ID — prefers Keychain, falls back to UserDefaults
    /// for backwards compat with pre-P3 installs.
    func userID() -> String? {
        if let kc = KeychainStore.shared.get(.signedInUserID), !kc.isEmpty {
            return kc
        }
        let ud = UserDefaults.standard.string(forKey: AppStorageKey.signedInUserID)
        return (ud?.isEmpty == false) ? ud : nil
    }

    /// Sign out — clears Keychain and mirrors empty to AppStorage so
    /// observers re-render.
    func signOut() {
        KeychainStore.shared.delete(.signedInUserID)
        UserDefaults.standard.set("", forKey: AppStorageKey.signedInUserID)
        UserDefaults.standard.set("", forKey: AppStorageKey.signedInUserName)
        UserDefaults.standard.set("", forKey: AppStorageKey.signedInUserEmail)
    }
}
