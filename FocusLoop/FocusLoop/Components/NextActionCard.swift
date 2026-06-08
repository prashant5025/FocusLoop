import SwiftUI

/// The hero "one clear next action" card on Today. A readable content card (not glass).
struct NextActionCard: View {
    let actionText: String
    var taskTitle: String?
    var estimatedMinutes: Int?
    var suggestedFocusMinutes: Int?
    var onStartFocus: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label("Your next tiny action", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)

            Text(actionText)
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

            if let taskTitle {
                Text("From: \(taskTitle)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let estimatedMinutes {
                Label("About \(estimatedMinutes) min", systemImage: "clock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let onStartFocus {
                GlassPrimaryButton("Start focus", systemImage: "play.fill", action: onStartFocus)
                    .padding(.top, Theme.Spacing.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Next tiny action: \(actionText)")
    }
}

#Preview("Next action") {
    NextActionCard(
        actionText: "Open the email and read it once",
        taskTitle: "Reply to landlord about the lease",
        estimatedMinutes: 2,
        suggestedFocusMinutes: 5,
        onStartFocus: {}
    )
    .padding()
    .background(Color(.systemGroupedBackground))
}
