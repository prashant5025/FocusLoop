import SwiftUI

/// A gentle routine card. Uses "Restart today" language — never "failed streak".
struct RoutineCard: View {
    let routine: Routine
    var onStart: (() -> Void)?

    private var missedToday: Bool {
        guard let last = routine.lastCompletedAt else { return true }
        return !Calendar.current.isDateInToday(last)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.m) {
                Image(systemName: routine.symbol)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(routine.name)
                        .font(.headline)
                    if !routine.scheduleDescription.isEmpty {
                        Text(routine.scheduleDescription)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }

            if !routine.stepTitles.isEmpty {
                Text(routine.stepTitles.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if let onStart {
                Button {
                    Haptics.tap()
                    onStart()
                } label: {
                    Label(missedToday ? "Restart today" : "Start", systemImage: "play.circle")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.glass)
                .tint(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Routine: \(routine.name). \(routine.scheduleDescription)")
    }
}

#Preview("Routine card") {
    VStack(spacing: 16) {
        ForEach(SampleData.routines()) { RoutineCard(routine: $0, onStart: {}) }
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}
