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
        /// OpenRouter models may search the web.
        public static let webSearch = "webSearch"

        #if DEBUG
            /// UI tests (`-in-memory`) start from default settings and leave yours alone: what was
            /// saved is set aside at the start of a test launch and put back on the next launch.
            /// Call it before anything reads the settings, as the app's `init` does.
            public static func setAsideForUITests(arguments: [String] = ProcessInfo.processInfo.arguments) {
                let defaults = UserDefaults.standard
                let keys = [choice, openRouterModel, favoriteModels, webSearch, "scheme"]
                let backupKey = "settingsBeforeUITests"
                if let backup = defaults.dictionary(forKey: backupKey) {
                    for key in keys { defaults.set(backup[key], forKey: key) }
                    defaults.removeObject(forKey: backupKey)
                }
                guard arguments.contains("-in-memory") else { return }
                // What's saved, not what a launch argument says for this run.
                let persisted = Bundle.main.bundleIdentifier.flatMap(defaults.persistentDomain(forName:)) ?? [:]
                defaults.set(persisted.filter { keys.contains($0.key) }, forKey: backupKey)
                for key in keys { defaults.removeObject(forKey: key) }
            }
        #endif
    }

    /// Secrets.xcconfig, then what the person saved on the Settings screen on top.
    public static func current(bundle: Bundle = .main, defaults: UserDefaults = .standard) -> ModelSettings {
        fromBundle(bundle).overlaid(
            openRouterKey: KeyStore.openRouterKey,
            openRouterModel: defaults.string(forKey: Saved.openRouterModel),
            choice: defaults.string(forKey: Saved.choice).flatMap(ModelChoice.init(rawValue:)),
            webSearch: defaults.bool(forKey: Saved.webSearch))
    }

    /// These settings with the saved values on top. Empty or missing values keep what's there.
    public func overlaid(
        openRouterKey: String?, openRouterModel: String?, choice: ModelChoice?, webSearch: Bool = false
    ) -> ModelSettings {
        var settings = self
        if let key = openRouterKey?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
            settings.openRouterKey = key
        }
        if let model = openRouterModel?.trimmingCharacters(in: .whitespaces), !model.isEmpty {
            settings.openRouterModel = model
        }
        if let choice { settings.choice = choice }
        if webSearch { settings.webSearch = true }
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
