import WidgetKit
import SwiftUI

struct NextActionEntry: TimelineEntry {
    let date: Date
    let snapshot: NextActionSnapshot?
}

struct NextActionProvider: TimelineProvider {
    private var sample: NextActionSnapshot {
        NextActionSnapshot(actionText: "Open the email and read it once",
                           taskTitle: "Reply to landlord", estimatedMinutes: 2, updatedAt: Date())
    }

    func placeholder(in context: Context) -> NextActionEntry {
        NextActionEntry(date: Date(), snapshot: sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextActionEntry) -> Void) {
        let snap = context.isPreview ? sample : (SharedStore.readNextAction() ?? sample)
        completion(NextActionEntry(date: Date(), snapshot: snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextActionEntry>) -> Void) {
        let entry = NextActionEntry(date: Date(), snapshot: SharedStore.readNextAction())
        // Refresh periodically as a backstop; the app also reloads timelines on changes.
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct NextActionWidgetView: View {
    var entry: NextActionEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let snapshot = entry.snapshot {
            content(snapshot)
        } else {
            emptyState
        }
    }

    @ViewBuilder
    private func content(_ snapshot: NextActionSnapshot) -> some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("Next", systemImage: "sparkles").font(.caption2).widgetAccentable()
                Text(snapshot.actionText).font(.headline).lineLimit(2)
            }
        default:
            VStack(alignment: .leading, spacing: 8) {
                Label("Your next tiny action", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetBrand.accent)
                    .lineLimit(1)
                Text(snapshot.actionText)
                    .font(family == .systemSmall ? .subheadline.weight(.semibold) : .title3.weight(.semibold))
                    .lineLimit(family == .systemSmall ? 3 : 2)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if let minutes = snapshot.estimatedMinutes {
                    Label("About \(minutes) min", systemImage: "clock")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("FocusLoop", systemImage: "sun.max")
                .font(.caption.weight(.semibold))
                .foregroundStyle(WidgetBrand.accent)
            Text("Open the app to pick your next tiny action.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct NextActionWidget: Widget {
    let kind = "NextActionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NextActionProvider()) { entry in
            NextActionWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Next Action")
        .description("Your one clear next thing, always a glance away.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

#Preview("Next Action — small", as: .systemSmall) {
    NextActionWidget()
} timeline: {
    NextActionEntry(date: .now, snapshot: NextActionSnapshot(
        actionText: "Put one dish in the dishwasher", taskTitle: "Tidy the kitchen",
        estimatedMinutes: 2, updatedAt: .now))
}

#Preview("Next Action — medium", as: .systemMedium) {
    NextActionWidget()
} timeline: {
    NextActionEntry(date: .now, snapshot: nil)
}
