import Foundation

/// Where the app finds the backend. Defaults to localhost for development; can be overridden
/// at runtime from Settings (stored in UserDefaults) or via the `BackendBaseURL` Info.plist key.
enum AppConfig {
    static let consentVersion = "2026-06-07"

    private static let overrideKey = "BackendBaseURLOverride"

    static var baseURL: URL {
        if let override = UserDefaults.standard.string(forKey: overrideKey),
           let url = URL(string: override) {
            return url
        }
        if let fromPlist = Bundle.main.object(forInfoDictionaryKey: "BackendBaseURL") as? String,
           let url = URL(string: fromPlist) {
            return url
        }
        return URL(string: "http://localhost:8000")!
    }

    static func setBaseURLOverride(_ string: String?) {
        if let string, !string.trimmingCharacters(in: .whitespaces).isEmpty {
            UserDefaults.standard.set(string, forKey: overrideKey)
        } else {
            UserDefaults.standard.removeObject(forKey: overrideKey)
        }
    }
}
