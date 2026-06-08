import ActivityKit
import WidgetKit
import SwiftUI

/// The focus-session Live Activity: a Lock Screen card + Dynamic Island presentations.
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            lockScreen(context)
                .activityBackgroundTint(Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Focus", systemImage: "timer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WidgetBrand.accentDark)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timerText(context)
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .frame(maxWidth: 70)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.taskTitle)
                        .font(.caption)
                        .lineLimit(1)
                        .foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let step = context.state.stepTitle {
                        Text(step).font(.footnote).lineLimit(1)
                    }
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(WidgetBrand.accentDark)
            } compactTrailing: {
                timerText(context).monospacedDigit().frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(WidgetBrand.accentDark)
            }
        }
    }

    private func lockScreen(_ context: ActivityViewContext<FocusActivityAttributes>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "timer")
                .font(.title2)
                .foregroundStyle(WidgetBrand.accentDark)
            VStack(alignment: .leading, spacing: 3) {
                Text(context.attributes.taskTitle)
                    .font(.headline)
                    .lineLimit(1)
                if let step = context.state.stepTitle {
                    Text(step)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            timerText(context)
                .font(.title.monospacedDigit().weight(.bold))
        }
        .padding()
    }

    @ViewBuilder
    private func timerText(_ context: ActivityViewContext<FocusActivityAttributes>) -> some View {
        if context.state.isPaused {
            Text("Paused")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        } else {
            Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                .multilineTextAlignment(.trailing)
        }
    }
}
