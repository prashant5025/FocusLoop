import SwiftUI

// MARK: - Content cards (NOT glass)
// Per the design direction, glass is reserved for chrome (tab bar, FABs, toolbars, sheets,
// segmented controls, primary buttons). Content cards stay solid and highly readable.

extension View {
    /// A large, rounded, highly-readable content card on a system background. No glass.
    func contentCard(
        padding: CGFloat = Theme.Spacing.l,
        cornerRadius: CGFloat = Theme.Radius.card,
        fill: Color = Color(.secondarySystemGroupedBackground)
    ) -> some View {
        self
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .shadow(color: Theme.Shadow.color, radius: Theme.Shadow.radius, y: Theme.Shadow.y)
    }
}

// MARK: - Liquid Glass helpers (the restrained, allowed surfaces)

extension View {
    /// Apply a tinted, interactive Liquid Glass surface in a rounded-rect shape.
    func glassPanel(
        cornerRadius: CGFloat = Theme.Radius.button,
        tint: Color? = nil,
        interactive: Bool = true
    ) -> some View {
        let glass: Glass = {
            var g = Glass.regular
            if let tint { g = g.tint(tint) }
            if interactive { g = g.interactive() }
            return g
        }()
        return self.glassEffect(
            glass,
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }

    /// Apply a capsule-shaped Liquid Glass surface (chips, FABs).
    func glassCapsule(tint: Color? = nil, interactive: Bool = true) -> some View {
        let glass: Glass = {
            var g = Glass.regular
            if let tint { g = g.tint(tint) }
            if interactive { g = g.interactive() }
            return g
        }()
        return self.glassEffect(glass, in: Capsule())
    }
}

// MARK: - Reduce Motion

extension View {
    /// Run an animation only when Reduce Motion is off; otherwise apply changes instantly.
    @ViewBuilder
    func motionAnimation<V: Equatable>(
        _ animation: Animation,
        value: V,
        reduceMotion: Bool
    ) -> some View {
        if reduceMotion {
            self
        } else {
            self.animation(animation, value: value)
        }
    }
}
