import SwiftUI

/// A single weekly metric on the Insights screen. Readable content card (not glass).
struct InsightMetricCard: View {
    let title: String
    let value: String
    var caption: String?
    var systemImage: String
    var tint: Color = Theme.accent

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)

            Text(value)
                .font(.system(.title, design: .rounded).weight(.bold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)

            if let caption {
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value)\(caption.map { ". \($0)" } ?? "")")
    }
}

#Preview("Metric cards") {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
        InsightMetricCard(title: "Focus sessions", value: "8", caption: "this week",
                          systemImage: "timer")
        InsightMetricCard(title: "Tasks started", value: "12", caption: "starts count!",
                          systemImage: "flag.checkered", tint: .orange)
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}
