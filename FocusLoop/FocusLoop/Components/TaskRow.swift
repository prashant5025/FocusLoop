import SwiftUI

/// A single task row: completion toggle, title, and a calm metadata line.
struct TaskRow: View {
    let task: TaskItem
    var showsChevron: Bool = false
    var onToggle: (() -> Void)?
    var onTap: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Button {
                Haptics.success()
                onToggle?()
            } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Theme.accent : Color.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isDone ? "Mark not done" : "Mark done")

            VStack(alignment: .leading, spacing: 6) {
                Text(task.title)
                    .font(.body.weight(.medium))
                    .strikethrough(task.isDone, color: .secondary)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: Theme.Spacing.s) {
                    EnergyChip(energy: task.energy, compact: true)
                    Label(task.context.label, systemImage: task.context.symbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Label("\(task.estimatedMinutes)m", systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .labelStyle(.titleAndIcon)
            }

            Spacer(minLength: 0)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { onTap?() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(onTap != nil ? .isButton : [])
        .accessibilityAction(named: task.isDone ? "Mark not done" : "Mark done") {
            onToggle?()
        }
    }

    private var accessibilityText: String {
        let status = task.isDone ? "Completed" : "Not done"
        return "\(task.title). \(status). \(task.energy.label). About \(task.estimatedMinutes) minutes."
    }
}

#Preview("Task rows") {
    let tasks = SampleData.tasks()
    return List {
        TaskRow(task: tasks[0], showsChevron: true, onToggle: {}, onTap: {})
        TaskRow(task: tasks[4], onToggle: {})
    }
}
