import SwiftUI
import UIKit

/// App-wide appearance preferences (a premium feature). A single observable source of truth,
/// persisted in UserDefaults and read by `Theme.accent` + the root view so changes apply live.
@Observable
final class AppearanceManager {
    static let shared = AppearanceManager()

    enum Accent: String, CaseIterable, Identifiable {
        case teal, indigo, blue, rose, green, violet
        var id: String { rawValue }

        /// All adaptive (system) colors so they read well in light and dark.
        var color: Color {
            switch self {
            case .teal: .accentColor   // the brand default (asset-driven)
            case .indigo: .indigo
            case .blue: .blue
            case .rose: .pink
            case .green: .green
            case .violet: .purple
            }
        }

        var label: String {
            switch self {
            case .teal: "Teal"
            case .indigo: "Indigo"
            case .blue: "Blue"
            case .rose: "Rose"
            case .green: "Green"
            case .violet: "Violet"
            }
        }
    }

    enum AppIcon: String, CaseIterable, Identifiable {
        case teal, indigo, rose, midnight
        var id: String { rawValue }
        /// nil = the primary app icon; otherwise the asset-catalog App Icon set name.
        var alternateName: String? {
            switch self {
            case .teal: nil
            case .indigo: "AppIcon-Indigo"
            case .rose: "AppIcon-Rose"
            case .midnight: "AppIcon-Midnight"
            }
        }
        var previewAsset: String {
            switch self {
            case .teal: "IconPreview-Teal"
            case .indigo: "IconPreview-Indigo"
            case .rose: "IconPreview-Rose"
            case .midnight: "IconPreview-Midnight"
            }
        }
        var label: String { rawValue.capitalized }
    }

    enum SchemePreference: String, CaseIterable, Identifiable {
        case system, light, dark
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    var accent: Accent {
        didSet { UserDefaults.standard.set(accent.rawValue, forKey: Keys.accent) }
    }
    var scheme: SchemePreference {
        didSet { UserDefaults.standard.set(scheme.rawValue, forKey: Keys.scheme) }
    }
    var comfortableReading: Bool {
        didSet { UserDefaults.standard.set(comfortableReading, forKey: Keys.reading) }
    }
    var icon: AppIcon {
        didSet { UserDefaults.standard.set(icon.rawValue, forKey: Keys.icon) }
    }

    private enum Keys {
        static let accent = "appearance.accent"
        static let scheme = "appearance.scheme"
        static let reading = "appearance.reading"
        static let icon = "appearance.icon"
    }

    private init() {
        let d = UserDefaults.standard
        accent = Accent(rawValue: d.string(forKey: Keys.accent) ?? "") ?? .teal
        scheme = SchemePreference(rawValue: d.string(forKey: Keys.scheme) ?? "") ?? .system
        comfortableReading = d.bool(forKey: Keys.reading)
        icon = AppIcon(rawValue: d.string(forKey: Keys.icon) ?? "") ?? .teal
    }

    /// Apply the chosen alternate app icon. Must run on the main actor (UIKit).
    @MainActor
    func applyIcon() {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        let target = icon.alternateName
        guard UIApplication.shared.alternateIconName != target else { return }
        UIApplication.shared.setAlternateIconName(target) { _ in }
    }

    var accentColor: Color { accent.color }
    var colorScheme: ColorScheme? { scheme.colorScheme }
    var fontDesign: Font.Design? { comfortableReading ? .rounded : nil }

    /// Reset to the free default look (used when a user's Plus access lapses, if desired).
    func resetToDefault() {
        accent = .teal
        scheme = .system
        comfortableReading = false
        icon = .teal
    }
}
