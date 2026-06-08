import SwiftUI

/// A chat bubble for the coach conversation. Readable content (not glass).
struct CoachBubble: View {
    let message: CoachMessage

    var body: some View {
        HStack {
            if message.isUser { Spacer(minLength: 40) }

            VStack(alignment: .leading, spacing: 6) {
                if message.isSafetyMessage {
                    Label("Support", systemImage: "lifepreserver")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.pink)
                }
                Text(message.content)
                    .font(.body)
                    .foregroundStyle(foreground)
                    .textSelection(.enabled)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .background(background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            if !message.isUser { Spacer(minLength: 40) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(message.isUser ? "You" : "Coach")\(message.isSafetyMessage ? " (support message)" : ""): \(message.content)")
    }

    private var background: Color {
        if message.isSafetyMessage { return Color.pink.opacity(0.12) }
        return message.isUser ? Theme.accent : Color(.secondarySystemBackground)
    }

    private var foreground: Color {
        message.isUser && !message.isSafetyMessage ? .white : .primary
    }
}

#Preview("Coach bubbles") {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(SampleData.coachMessages()) { CoachBubble(message: $0) }
            CoachBubble(message: CoachMessage(
                role: "assistant",
                content: "You deserve support from a person who can be with you. If you might be in danger, please reach out: 988 (US).",
                isSafetyMessage: true))
        }
        .padding()
    }
}
