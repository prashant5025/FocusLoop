import SwiftUI

/// The app's primary call-to-action. Uses prominent Liquid Glass with the brand tint.
struct GlassPrimaryButton: View {
    let title: String
    var systemImage: String?
    var isLoading: Bool = false
    var role: ButtonRole?
    let action: () -> Void

    init(
        _ title: String,
        systemImage: String? = nil,
        isLoading: Bool = false,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(role: role) {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.glassProminent)
        .tint(Theme.accent)
        .disabled(isLoading)
        .accessibilityLabel(title)
    }
}

#Preview("Primary buttons") {
    VStack(spacing: 16) {
        GlassPrimaryButton("Start focus", systemImage: "play.fill") {}
        GlassPrimaryButton("Organizing…", isLoading: true) {}
    }
    .padding()
}
