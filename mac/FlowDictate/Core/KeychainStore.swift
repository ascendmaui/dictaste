import Foundation
import Security

/// Secure credential store backed by the macOS login Keychain, with automatic
/// one-time migration and scrubbing of legacy plaintext `UserDefaults` keys.
enum KeychainStore {
    enum Account: String, CaseIterable {
        case licenseKey = "proLicenseKey"
        case openAIKey = "openAIAPIKey"
        case nvidiaKey = "nvidiaAPIKey"
        case geminiKey = "geminiAPIKey"
        case grokKey = "grokAPIKey"
    }

    private static let service = "com.johnmatveyev.flowdictate.credentials"
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [Account: String] = [:]
    nonisolated(unsafe) private static var didMigrate = false

    static func get(_ account: Account) -> String {
        migrateLegacyDefaultsIfNeeded()
        lock.lock()
        if let cached = cache[account] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let value = readFromKeychain(account)
            ?? UserDefaults.standard.string(forKey: account.rawValue)
            ?? ""

        lock.lock()
        cache[account] = value
        lock.unlock()
        return value
    }

    static func set(_ value: String, for account: Account) {
        migrateLegacyDefaultsIfNeeded()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)

        lock.lock()
        cache[account] = trimmed
        lock.unlock()

        if trimmed.isEmpty {
            deleteFromKeychain(account)
            UserDefaults.standard.removeObject(forKey: account.rawValue)
            return
        }

        if writeToKeychain(trimmed, for: account) {
            // Scrub any legacy plaintext copy once Keychain write succeeds.
            UserDefaults.standard.removeObject(forKey: account.rawValue)
        }
    }

    /// Deletes all stored API and license keys from Keychain, cache, and legacy UserDefaults.
    static func clearAll() {
        lock.lock()
        for account in Account.allCases {
            cache[account] = ""
        }
        lock.unlock()

        for account in Account.allCases {
            deleteFromKeychain(account)
            UserDefaults.standard.removeObject(forKey: account.rawValue)
        }
    }

    static func migrateLegacyDefaultsIfNeeded() {
        lock.lock()
        if didMigrate {
            lock.unlock()
            return
        }
        didMigrate = true
        lock.unlock()

        for account in Account.allCases {
            guard let legacy = UserDefaults.standard.string(forKey: account.rawValue)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                  !legacy.isEmpty
            else {
                UserDefaults.standard.removeObject(forKey: account.rawValue)
                continue
            }

            if let existing = readFromKeychain(account), !existing.isEmpty {
                // Keychain already has a value; scrub the plaintext copy.
                UserDefaults.standard.removeObject(forKey: account.rawValue)
                lock.lock()
                cache[account] = existing
                lock.unlock()
            } else if writeToKeychain(legacy, for: account) {
                UserDefaults.standard.removeObject(forKey: account.rawValue)
                lock.lock()
                cache[account] = legacy
                lock.unlock()
            }
        }
    }

    // MARK: - Low-level Security framework helpers

    private static func baseQuery(for account: Account) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account.rawValue,
        ]
    }

    private static func readFromKeychain(_ account: Account) -> String? {
        var query = baseQuery(for: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let string = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return string
    }

    @discardableResult
    private static func writeToKeychain(_ value: String, for account: Account) -> Bool {
        let data = Data(value.utf8)
        let query = baseQuery(for: account)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            for (k, v) in attributes { addQuery[k] = v }
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            return addStatus == errSecSuccess
        }
        return false
    }

    private static func deleteFromKeychain(_ account: Account) {
        let query = baseQuery(for: account)
        _ = SecItemDelete(query as CFDictionary)
    }
}

/// Centralized URL allowlisting, prompt isolation, and secret-redaction helpers for macOS.
enum SecurityPolicy {
    static let canonicalBaseURL = URL(string: "https://dictaste.com")!
    static let canonicalRepoURL = URL(string: "https://github.com/ascendmaui/dictaste")!

    private static let allowedManagedHosts: Set<String> = [
        "dictaste.com",
        "www.dictaste.com",
    ]

    /// Validates `apiBaseURL` before sending bearer license keys or user transcripts.
    /// Rejects cleartext HTTP, embedded credentials, and non-Dictaste hosts; migrates
    /// legacy `dictaste.vercel.app` overrides to `https://dictaste.com`.
    static func validatedAPIBaseURL(override rawOverride: String?) -> URL {
        guard let raw = rawOverride?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty
        else {
            return canonicalBaseURL
        }

        guard var components = URLComponents(string: raw),
              let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased(),
              components.user == nil,
              components.password == nil,
              components.query == nil,
              components.fragment == nil
        else {
            return canonicalBaseURL
        }

        if host == "dictaste.vercel.app" {
            UserDefaults.standard.set(canonicalBaseURL.absoluteString, forKey: "apiBaseURL")
            return canonicalBaseURL
        }

        #if DEBUG
        if (scheme == "http" || scheme == "https") && (host == "localhost" || host == "127.0.0.1") {
            components.path = ""
            return components.url ?? canonicalBaseURL
        }
        #endif

        guard scheme == "https", allowedManagedHosts.contains(host) else {
            return canonicalBaseURL
        }

        components.path = ""
        return components.url ?? canonicalBaseURL
    }

    /// Validates an optional localhost OpenAI-compatible server URL (Ollama / LM Studio).
    /// Restricts cleartext `http://` strictly to loopback addresses with no embedded credentials.
    static func validatedLocalLLMBaseURL(_ raw: String?) -> URL? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty
        else {
            return URL(string: "http://127.0.0.1:11434/v1")
        }

        guard var components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased(),
              scheme == "http" || scheme == "https",
              host == "localhost" || host == "127.0.0.1" || host == "::1",
              components.user == nil,
              components.password == nil,
              components.query == nil,
              components.fragment == nil
        else {
            return nil
        }

        let cleanPath = components.path.replacingOccurrences(of: #"/+$"#, with: "", options: .regularExpression)
        components.path = cleanPath.isEmpty ? "/v1" : cleanPath
        return components.url
    }

    /// Validates an LLM model identifier so arbitrary control characters cannot be injected.
    static func validatedModelIdentifier(_ raw: String?, fallback: String) -> String {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              trimmed.count <= 120,
              trimmed.range(of: #"^[A-Za-z0-9._:/-]+$"#, options: .regularExpression) != nil
        else {
            return fallback
        }
        return trimmed
    }

    /// Validates a voice identifier before interpolating into URL paths or payloads.
    static func isSafeVoiceIdentifier(_ id: String) -> Bool {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 80 else { return false }
        return trimmed.range(of: #"^[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil
    }

    /// Wraps raw speech inside `<transcript>` tags while neutralizing embedded tag breakouts.
    static func wrapUntrustedTranscript(_ text: String) -> String {
        let escaped = text.replacingOccurrences(
            of: #"(?i)<\s*(/?\s*transcript\b[^>]*>)"#,
            with: "<\u{200B}$1",
            options: .regularExpression
        )
        return "<transcript>\n\(escaped)\n</transcript>"
    }

    /// Scrubs API keys, bearer tokens, and query-string keys from error strings before display/logging.
    static func redactSecrets(_ message: String) -> String {
        guard !message.isEmpty else { return message }
        var out = message
        let patterns = [
            #"(?i)bearer\s+[A-Za-z0-9._~+/=-]+"#,
            #"\b(?:sk|rk|pk)-[A-Za-z0-9_-]{10,}"#,
            #"\bxai-[A-Za-z0-9_-]{10,}"#,
            #"\bnvapi-[A-Za-z0-9_-]{10,}"#,
            #"\bAIza[A-Za-z0-9_-]{16,}"#,
            #"\b(?:dt|fd)_(?:live|test|dev)_[A-Za-z0-9_-]{8,}"#,
            #"(?i)([?&](?:api_?)?key=)[^&\s]+"#,
        ]
        for (idx, pattern) in patterns.enumerated() {
            let replacement = idx == patterns.count - 1 ? "$1[REDACTED]" : "[REDACTED]"
            out = out.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        return out
    }
}
