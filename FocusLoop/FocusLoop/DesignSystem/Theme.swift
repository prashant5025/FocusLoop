import SwiftUI

/// Calm, spacious design tokens. One brand accent (see Assets `AccentColor`), Apple system
/// colors everywhere else, generous spacing, and large rounded cards.
enum Theme {
    /// The brand accent. Resolves from the user's appearance choice (a premium feature);
    /// defaults to the asset-driven brand teal. Reading it inside a view body tracks changes,
    /// so the whole app recolors live when the accent is changed.
    static var accent: Color { AppearanceManager.shared.accentColor }

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let card: CGFloat = 24
        static let chip: CGFloat = 16
        static let button: CGFloat = 20
        static let sheet: CGFloat = 28
    }

    /// Soft, calm shadow for content cards (never harsh).
    enum Shadow {
        static let color = Color.black.opacity(0.06)
        static let radius: CGFloat = 12
        static let y: CGFloat = 4
    }
}

extension ShapeStyle where Self == Color {
    /// Convenience for the brand accent in `fill`/`foregroundStyle` positions.
    static var brand: Color { Theme.accent }
}
