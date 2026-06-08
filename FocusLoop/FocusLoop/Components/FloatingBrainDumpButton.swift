import SwiftUI

/// Floating action button for a quick brain dump. Circular Liquid Glass surface.
struct FloatingBrainDumpButton: View {
    var systemImage: String = "brain.head.profile"
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 64, height: 64)
                .contentShape(Circle())
        }
        .glassEffect(.regular.interactive(), in: Circle())
        .accessibilityLabel("Brain dump")
        .accessibilityHint("Capture everything on your mind")
    }
}

#Preview("Brain dump FAB") {
    ZStack(alignment: .bottomTrailing) {
        Color(.systemGroupedBackground).ignoresSafeArea()
        FloatingBrainDumpButton {}
            .padding(24)
    }
}
