import SwiftUI

/// Large, calm circular countdown ring for the focus timer.
struct FocusTimerRing: View {
    /// Fraction remaining, 0...1.
    let progress: Double
    let timeText: String
    var subtitle: String?
    var lineWidth: CGFloat = 18

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.18), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(
                    Theme.accent,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .linear(duration: 0.3), value: progress)

            VStack(spacing: 6) {
                Text(timeText)
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let subtitle {
                    Text(subtitle)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(lineWidth * 2)
        }
        .padding(lineWidth / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time remaining")
        .accessibilityValue(subtitle.map { "\(timeText). \($0)" } ?? timeText)
    }
}

#Preview("Timer ring") {
    FocusTimerRing(progress: 0.65, timeText: "06:30", subtitle: "Open the email and read it once")
        .frame(width: 300, height: 300)
        .padding()
}
