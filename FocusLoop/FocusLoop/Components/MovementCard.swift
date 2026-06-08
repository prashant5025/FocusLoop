import SwiftUI
import Charts

/// Premium "movement & focus" card for Insights. Reads from `HealthService` (on-device only).
struct MovementCard: View {
    var service = HealthService.shared
    var onConnect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label("Movement & focus", systemImage: "figure.walk.motion")
                .font(.headline)
                .labelStyle(.titleAndIcon)
                .foregroundStyle(Theme.accent)

            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    @ViewBuilder
    private var content: some View {
        if !service.isAvailable {
            note("Health data isn't available on this device.")
        } else if !service.authorized {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Text("See how moving relates to your focus. Your Health data stays on your device — it's never sent anywhere.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                GlassPrimaryButton("Connect Apple Health", systemImage: "heart.fill", action: onConnect)
            }
        } else if !service.hasData {
            note("No movement logged yet this week. It'll show up here as you move.")
        } else {
            populated
        }
    }

    private var populated: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                stat("\(service.totalSteps.formatted())", "steps")
                Spacer()
                stat("\(service.exerciseMinutes)m", "exercise")
                Spacer()
                stat("\(service.activeDays)", "active days")
            }

            Chart(service.weeklySteps) { day in
                BarMark(x: .value("Day", day.label), y: .value("Steps", day.steps))
                    .foregroundStyle(Theme.accent)
                    .cornerRadius(Theme.Spacing.xs)
            }
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) }
            .frame(height: 140)
            .accessibilityLabel("Steps each day this week")
            .accessibilityValue(service.weeklySteps.map { "\($0.label): \($0.steps)" }.joined(separator: ", "))

            Text("Movement and focus often go together. You moved on \(service.activeDays) of the last 7 days — that's worth celebrating.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("Movement — populated") {
    let service = HealthService.shared
    service.demoMode = true
    return ScrollView {
        MovementCard(service: service, onConnect: {})
            .padding()
            .task { await service.loadWeek() }
    }
    .background(Color(.systemGroupedBackground))
}
