import Foundation
import Security

/// Parent login for Parent Access (screen 27).
///
/// • Parent Access (27) opens with a 3-number passcode: `checkPasscode` / `passcodeLength` below.
///   DEMO ONLY: the passcode is fixed to "123". Replace it before a real release.
/// • The account functions further down (user name + password in the Keychain) are kept but
///   are not used by Parent Access right now.
///
/// • A parent can create their own account ("New user"). The user name and password are kept
///   in the iPad's Keychain (encrypted by iOS), never in UserDefaults or in the code.
/// • "Forgot password" lets a grown-up set a new password after a simple grown-up check.
/// • DEMO ONLY: the fixed login "123" / "123" also works, so the app can be shown without
///   making an account. Remove `demoUser` / `demoPassword` before a real release.
enum AuthService {
    // MARK: - Parent Mode passcode (used by 27 Parent Access)

    /// How many numbers the Parent Mode passcode has.
    static let passcodeLength = 3
    /// DEMO ONLY: fixed passcode until a real parent passcode can be set. Remove before a real release.
    private static let passcode = "123"

    static func checkPasscode(_ code: String) -> Bool {
        code == passcode
    }

    private static let demoUser = "123"
    private static let demoPassword = "123"

    private static let service = "Dyslexic.parentAccount"

    /// The parent account saved on this iPad, if one was created.
    static var savedUser: String? { readAccount()?.user }
    static var hasAccount: Bool { savedUser != nil }

    static func checkParent(user: String, password: String) -> Bool {
        let user = user.trimmingCharacters(in: .whitespaces)
        if user == demoUser && password == demoPassword { return true }
        guard let saved = readAccount() else { return false }
        return saved.user.caseInsensitiveCompare(user) == .orderedSame && saved.password == password
    }

    /// Creates (or replaces) the parent account on this iPad. Returns false if the Keychain refused.
    @discardableResult
    static func createAccount(user: String, password: String) -> Bool {
        deleteAccount()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: user.trimmingCharacters(in: .whitespaces),
            kSecValueData as String: Data(password.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    /// Sets a new password for the saved account (after "Forgot password").
    @discardableResult
    static func resetPassword(to password: String) -> Bool {
        guard let user = savedUser else { return false }
        return createAccount(user: user, password: password)
    }

    // MARK: - Keychain

    private static func readAccount() -> (user: String, password: String)? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let dict = item as? [String: Any],
              let user = dict[kSecAttrAccount as String] as? String,
              let data = dict[kSecValueData as String] as? Data,
              let password = String(data: data, encoding: .utf8) else { return nil }
        return (user, password)
    }

    private static func deleteAccount() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
