import SwiftUI

/// A tappable Liquid Glass chip used for quick coach prompts.
struct QuickPromptChip: View {
    let title: String
    var systemImage: String?
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            if let systemImage {
                Label(title, systemImage: systemImage)
                    .font(.subheadline.weight(.medium))
            } else {
                Text(title)
                    .font(.subheadline.weight(.medium))
            }
        }
        .buttonStyle(.glass)
        .tint(Theme.accent)
        .accessibilityLabel(title)
        .accessibilityHint("Inserts a prompt for the coach")
    }
}

#Preview("Quick prompts") {
    ScrollView(.horizontal) {
        HStack {
            QuickPromptChip("I'm overwhelmed", systemImage: "wind") {}
            QuickPromptChip("Help me start") {}
            QuickPromptChip("Break this down", systemImage: "scissors") {}
        }
        .padding()
    }
}
