import Foundation
import Security

/// Who answers in chat, picked on the Settings screen.
public enum ModelChoice: String, CaseIterable, Sendable {
    /// Apple's on-device model when it's on, else a cloud model set up in Secrets.xcconfig.
    case automatic
    /// OpenRouter, with the key and model saved on the Settings screen.
    case openRouter
}

extension ModelSettings {
    /// The UserDefaults keys the Settings screen saves to. The API key goes in the Keychain.
    public enum Saved {
        public static let choice = "modelChoice"
        public static let openRouterModel = "openRouterModel"
        /// The model ids starred in the picker, one per line, in the order they were starred.
        public static let favoriteModels = "favoriteModels"
    }

    /// Secrets.xcconfig, then what the person saved on the Settings screen on top.
    public static func current(bundle: Bundle = .main, defaults: UserDefaults = .standard) -> ModelSettings {
        fromBundle(bundle).overlaid(
            openRouterKey: KeyStore.openRouterKey,
            openRouterModel: defaults.string(forKey: Saved.openRouterModel),
            choice: defaults.string(forKey: Saved.choice).flatMap(ModelChoice.init(rawValue:)))
    }

    /// These settings with the saved values on top. Empty or missing values keep what's there.
    public func overlaid(openRouterKey: String?, openRouterModel: String?, choice: ModelChoice?) -> ModelSettings {
        var settings = self
        if let key = openRouterKey?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
            settings.openRouterKey = key
        }
        if let model = openRouterModel?.trimmingCharacters(in: .whitespaces), !model.isEmpty {
            settings.openRouterModel = model
        }
        if let choice { settings.choice = choice }
        return settings
    }
}

/// The OpenRouter key the person pasted, kept in the Keychain on this device only.
public enum KeyStore {
    private static let account = "OpenRouterAPIKey"
    private static var service: String { Bundle.main.bundleIdentifier ?? "PromptApp" }

    private static var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    /// The saved key, or "" when there is none.
    public static var openRouterKey: String {
        get {
            var search = query
            search[kSecReturnData as String] = true
            search[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: AnyObject?
            guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess,
                let data = result as? Data
            else { return "" }
            return String(bytes: data, encoding: .utf8) ?? ""
        }
        set {
            SecItemDelete(query as CFDictionary)
            let key = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else { return }
            var item = query
            item[kSecValueData as String] = Data(key.utf8)
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(item as CFDictionary, nil)
        }
    }
}
