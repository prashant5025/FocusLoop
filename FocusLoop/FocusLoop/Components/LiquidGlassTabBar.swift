import SwiftUI

/// Custom bottom tab bar rendered as a floating Liquid Glass capsule. One of the few surfaces
/// where glass is used, per the design direction.
struct LiquidGlassTabBar: View {
    @Binding var selection: AppTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicator

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(AppTab.allCases) { tab in
                    tabButton(tab)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .glassEffect(.regular.interactive(), in: Capsule())
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            Haptics.soft()
            if reduceMotion {
                selection = tab
            } else {
                withAnimation(.snappy(duration: 0.28)) { selection = tab }
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.symbol)
                    .symbolVariant(isSelected ? .fill : .none)
                    .font(.system(size: 18, weight: .semibold))
                Text(tab.title)
                    .font(.caption2.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? Theme.accent : Color.secondary)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(Theme.accent.opacity(0.14))
                        .matchedGeometryEffect(id: "tab", in: indicator)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview("Tab bar") {
    @Previewable @State var selection: AppTab = .today
    return ZStack(alignment: .bottom) {
        Color(.systemGroupedBackground).ignoresSafeArea()
        LiquidGlassTabBar(selection: $selection)
    }
}
