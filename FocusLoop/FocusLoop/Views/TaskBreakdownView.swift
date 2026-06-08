import SwiftUI
import SwiftData

/// The "Your plan" screen pushed after a brain dump is broken down by AI. Shows a gentle
/// summary, the one tiny next action, the full step list, optional reminders, and lets the
/// user save the plan as a task or jump straight into a focus session.
///
/// This view is PUSHED onto an existing NavigationStack (e.g. from BrainDumpView), so it does
/// NOT create its own stack.
struct TaskBreakdownView: View {
    let response: BreakdownResponseDTO
    let sourceTitle: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    /// Reminders the user has already scheduled this session (so the row can confirm gently).
    @State private var scheduledReminders: Set<ReminderSuggestionDTO> = []
    /// A gentle inline message if scheduling a reminder didn't go through.
    @State private var reminderError: String?

    private var bd: BreakdownDTO { response.breakdown }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                if response.flagged {
                    safetyBanner
                }

                summarySection
                nextActionSection
                stepsSection
                totalsRow

                if !bd.reminderSuggestions.isEmpty {
                    remindersSection
                }

                primaryActions

                safetyNoteFootnote
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Your plan")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Safety banner

    private var safetyBanner: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: "lifepreserver")
                .font(.title3)
                .foregroundStyle(.pink)
                .accessibilityHidden(true)

            Text(response.safetyMessage ?? "If things feel like too much, you don't have to do this alone. Support is here whenever you need it.")
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard(fill: Color.pink.opacity(0.12))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("A gentle note: \(response.safetyMessage ?? "Support is here whenever you need it.")")
    }

    // MARK: - Summary

    private var summarySection: some View {
        Text(bd.summary)
            .font(.title3)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Summary: \(bd.summary)")
    }

    // MARK: - Next action

    private var nextActionSection: some View {
        NextActionCard(
            actionText: bd.nextTinyAction,
            taskTitle: sourceTitle,
            estimatedMinutes: bd.steps.first?.estimatedMinutes,
            suggestedFocusMinutes: bd.suggestedFocusMinutes,
            onStartFocus: { startFocus() }
        )
    }

    // MARK: - Steps

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Steps")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: Theme.Spacing.s) {
                ForEach(Array(bd.steps.enumerated()), id: \.offset) { index, step in
                    stepRow(index: index, step: step)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stepRow(index: Int, step: BreakdownStepDTO) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Text("\(index + 1)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 24, alignment: .center)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text(step.title)
                    .font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: Theme.Spacing.s) {
                    EnergyChip(energy: step.energyLevel, compact: true)

                    Label(step.context.label, systemImage: step.context.symbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Label("\(step.estimatedMinutes)m", systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Step \(index + 1): \(step.title). \(step.energyLevel.label). \(step.context.label). About \(step.estimatedMinutes) minutes."
        )
    }

    // MARK: - Totals

    private var totalsRow: some View {
        HStack(spacing: Theme.Spacing.l) {
            Label("About \(bd.estimatedTotalMinutes) min total", systemImage: "hourglass")
            Spacer(minLength: Theme.Spacing.s)
            Label("\(bd.suggestedFocusMinutes) min focus", systemImage: "timer")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "About \(bd.estimatedTotalMinutes) minutes total. Suggested focus, \(bd.suggestedFocusMinutes) minutes."
        )
    }

    // MARK: - Reminders

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Reminders")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if let reminderError {
                Text(reminderError)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: Theme.Spacing.s) {
                ForEach(bd.reminderSuggestions, id: \.self) { reminder in
                    reminderRow(reminder)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func reminderRow(_ reminder: ReminderSuggestionDTO) -> some View {
        let isScheduled = scheduledReminders.contains(reminder)
        return HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(reminder.title)
                    .font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                Text("Suggested: \(reminder.suggestedTimeDescription)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if isScheduled {
                Label("In ~1h", systemImage: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.accent)
                    .labelStyle(.titleAndIcon)
                    .accessibilityLabel("Reminder set for about an hour from now")
            } else {
                Button {
                    scheduleReminder(reminder)
                } label: {
                    Label("Remind me in 1h", systemImage: "bell")
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
                .tint(Theme.accent)
                .accessibilityLabel("Remind me about \(reminder.title) in about an hour")
                .accessibilityHint("Schedules a reminder about an hour from now")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    // MARK: - Primary actions

    private var primaryActions: some View {
        VStack(spacing: Theme.Spacing.m) {
            GlassPrimaryButton("Add as task", systemImage: "plus.circle.fill") {
                addAsTask()
            }

            Button {
                startFocus()
            } label: {
                Label("Start focus", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.m)
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
            .accessibilityLabel("Start focus")
            .accessibilityHint("Begins a \(bd.suggestedFocusMinutes) minute focus session")
        }
        .padding(.top, Theme.Spacing.s)
    }

    // MARK: - Safety note

    private var safetyNoteFootnote: some View {
        Text(bd.safetyNote)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Theme.Spacing.s)
    }

    // MARK: - Actions

    private func startFocus() {
        appState.startFocus(
            FocusPreset(
                taskTitle: sourceTitle,
                stepTitle: bd.steps.first?.title,
                minutes: bd.suggestedFocusMinutes,
                taskID: nil
            )
        )
    }

    private func addAsTask() {
        let task = TaskItem(
            title: sourceTitle,
            estimatedMinutes: bd.estimatedTotalMinutes
        )
        task.steps = bd.steps.enumerated().map { index, step in
            TaskStep(
                title: step.title,
                estimatedMinutes: step.estimatedMinutes,
                energy: step.energyLevel,
                context: step.context,
                order: index
            )
        }
        modelContext.insert(task)
        try? modelContext.save()
        Haptics.success()
        dismiss()
    }

    private func scheduleReminder(_ reminder: ReminderSuggestionDTO) {
        reminderError = nil
        Task {
            await NotificationManager.scheduleReminder(
                title: reminder.title,
                body: bd.summary,
                after: 3600
            )
            scheduledReminders.insert(reminder)
            Haptics.soft()
        }
    }
}

// MARK: - Previews

private func sampleBreakdownResponse(flagged: Bool = false) -> BreakdownResponseDTO {
    BreakdownResponseDTO(
        breakdown: BreakdownDTO(
            summary: "Let's turn this into a few gentle steps. You don't have to do it all at once — one small thing is enough to start.",
            nextTinyAction: "Open the email and read it once",
            estimatedTotalMinutes: 15,
            suggestedFocusMinutes: 10,
            steps: [
                BreakdownStepDTO(
                    title: "Open the email and read it once",
                    estimatedMinutes: 2, energyLevel: .low, context: .digital
                ),
                BreakdownStepDTO(
                    title: "Jot the two answers in a note",
                    estimatedMinutes: 5, energyLevel: .medium, context: .digital
                ),
                BreakdownStepDTO(
                    title: "Write the reply and send",
                    estimatedMinutes: 8, energyLevel: .medium, context: .digital
                ),
            ],
            reminderSuggestions: [
                ReminderSuggestionDTO(
                    title: "Reply to the landlord",
                    suggestedTimeDescription: "Later this afternoon, when you have a calm moment"
                ),
            ],
            safetyNote: "This is a friendly plan, not professional advice. Adjust anything that doesn't fit."
        ),
        flagged: flagged,
        safetyMessage: flagged
            ? "It sounds like a lot is weighing on you right now. You deserve support — reaching out to someone you trust is a brave first step."
            : nil
    )
}

#Preview("Light") {
    NavigationStack {
        TaskBreakdownView(
            response: sampleBreakdownResponse(),
            sourceTitle: "Reply to landlord about the lease"
        )
    }
    .environment(AppState(backend: MockBackendService()))
    .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    NavigationStack {
        TaskBreakdownView(
            response: sampleBreakdownResponse(flagged: true),
            sourceTitle: "Reply to landlord about the lease"
        )
    }
    .environment(AppState(backend: MockBackendService()))
    .modelContainer(SampleData.previewContainer())
    .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    NavigationStack {
        TaskBreakdownView(
            response: sampleBreakdownResponse(),
            sourceTitle: "Reply to landlord about the lease"
        )
    }
    .environment(AppState(backend: MockBackendService()))
    .modelContainer(SampleData.previewContainer())
    .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    NavigationStack {
        TaskBreakdownView(
            response: sampleBreakdownResponse(),
            sourceTitle: "Reply to landlord about the lease"
        )
    }
    .environment(AppState(backend: MockBackendService()))
    .modelContainer(SampleData.previewContainer())
}
