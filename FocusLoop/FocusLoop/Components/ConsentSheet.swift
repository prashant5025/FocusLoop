import SwiftUI

/// AI consent sheet, shown before any AI feature is used. Presented modally (glass sheet).
struct ConsentSheet: View {
    /// Called with `true` if the user agrees, `false` if they decline.
    var onDecision: (Bool) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    Image(systemName: "hand.raised.fingers.spread")
                        .font(.largeTitle)
                        .foregroundStyle(Theme.accent)
                        .accessibilityHidden(true)

                    Text("Using the AI coach")
                        .font(.title2.weight(.bold))

                    Text("FocusLoop can use AI to break tasks down and chat with you. So you can decide, here's how it works:")
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        point("lock.shield", "Your tasks and notes stay on your device. We don't store your brain dumps or coach messages on our servers.")
                        point("paperplane", "When you use an AI feature, the text you send is processed to generate a response, then discarded.")
                        point("checkmark.shield", "A safety check runs on AI messages. If something sounds like a crisis, we'll share support resources.")
                        point("heart.text.square", "This is a supportive tool, not medical advice or therapy.")
                        point("trash", "You can delete all your data anytime in Settings.")
                    }

                    VStack(spacing: Theme.Spacing.m) {
                        GlassPrimaryButton("I agree — turn on AI", systemImage: "sparkles") {
                            onDecision(true)
                            dismiss()
                        }
                        Button("Not now") {
                            onDecision(false)
                            dismiss()
                        }
                        .font(.subheadline.weight(.medium))
                        .tint(.secondary)
                    }
                    .padding(.top, Theme.Spacing.s)
                }
                .padding(Theme.Spacing.xl)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { onDecision(false); dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(.regularMaterial)
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.accent)
                .frame(width: 26)
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
    }
}

#Preview("Consent") {
    Color(.systemGroupedBackground)
        .sheet(isPresented: .constant(true)) {
            ConsentSheet { _ in }
        }
}
