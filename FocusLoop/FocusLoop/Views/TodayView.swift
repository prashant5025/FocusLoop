import SwiftUI
import SwiftData
import WidgetKit

/// The "Today" tab: a calm starting point that surfaces one clear next action,
/// the top three tasks, an active routine, and gentle overwhelm support.
struct TodayView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \TaskItem.priorityRank, order: .forward)
    private var tasks: [TaskItem]

    @Query(sort: \Routine.name, order: .forward)
    private var routines: [Routine]

    // MARK: - Derived data

    /// Not-done tasks, highest priority first (lowest priorityRank).
    private var openTasks: [TaskItem] {
        tasks.filter { !$0.isDone }
    }

    /// The single highest-priority open task that drives the hero card.
    private var nextTask: TaskItem? {
        openTasks.first
    }

    /// The first not-done step of the next task, if it has steps.
    private var nextStep: TaskStep? {
        guard let nextTask else { return nil }
        return nextTask.steps
            .sorted { $0.order < $1.order }
            .first { !$0.isDone }
    }

    private var topThree: [TaskItem] {
        Array(openTasks.prefix(3))
    }

    private var activeRoutine: Routine? {
        routines.first { $0.isActive }
    }

    /// The text shown as the next tiny action (mirrors the hero card).
    private var nextActionText: String? {
        nextStep?.title ?? nextTask?.title
    }

    /// Changes whenever the snapshot the widget cares about would change.
    private var snapshotSignature: String {
        "\(nextTask?.id.uuidString ?? "none")|\(nextStep?.id.uuidString ?? "")|\(nextActionText ?? "")"
    }

    private func updateWidgetSnapshot() {
        guard let text = nextActionText else {
            SharedStore.writeNextAction(nil)
            WidgetCenter.shared.reloadAllTimelines()
            return
        }
        SharedStore.writeNextAction(NextActionSnapshot(
            actionText: text,
            taskTitle: nextTask?.title,
            estimatedMinutes: nextStep?.estimatedMinutes ?? nextTask?.estimatedMinutes,
            updatedAt: Date()
        ))
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Group {
                if tasks.isEmpty {
                    emptyState
                } else {
                    content
                }
            }
            .navigationTitle("Today")
            .task { updateWidgetSnapshot() }
            .onChange(of: snapshotSignature) { _, _ in updateWidgetSnapshot() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .overlay(alignment: .bottomTrailing) {
                FloatingBrainDumpButton {
                    appState.presentingBrainDump = true
                }
                .padding(Theme.Spacing.l)
            }
        }
    }

    // MARK: - Main content

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                greetingHeader

                nextActionSection

                if !topThree.isEmpty {
                    topTasksSection
                }

                if let activeRoutine {
                    routineSection(activeRoutine)
                }

                overwhelmButton
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Greeting

    private var greetingHeader: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(greeting)
                .font(.largeTitle.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(Date.now, format: .dateTime.weekday(.wide).month().day())
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Hello"
        }
    }

    // MARK: - Next action

    @ViewBuilder
    private var nextActionSection: some View {
        if let nextTask {
            NextActionCard(
                actionText: nextStep?.title ?? nextTask.title,
                taskTitle: nextTask.title,
                estimatedMinutes: nextStep?.estimatedMinutes ?? nextTask.estimatedMinutes,
                suggestedFocusMinutes: focusMinutes(for: nextTask),
                onStartFocus: { startFocus(for: nextTask, step: nextStep) }
            )
        } else {
            allCaughtUpCard
        }
    }

    /// Shown when there are tasks, but none are open (everything is done).
    private var allCaughtUpCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label("All caught up", systemImage: "checkmark.seal")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text("Nothing on the list right now. If something's on your mind, let it out.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            GlassPrimaryButton("Brain dump", systemImage: "brain.head.profile") {
                appState.presentingBrainDump = true
            }
            .padding(.top, Theme.Spacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("All caught up. Nothing on the list right now.")
    }

    // MARK: - Top 3

    private var topTasksSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Top 3 today")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: Theme.Spacing.s) {
                ForEach(topThree) { task in
                    TaskRow(
                        task: task,
                        showsChevron: true,
                        onToggle: { toggle(task) },
                        onTap: { startFocus(for: task, step: firstOpenStep(of: task)) }
                    )
                    if task.id != topThree.last?.id {
                        Divider()
                    }
                }
            }
            .contentCard()
        }
    }

    // MARK: - Routine

    private func routineSection(_ routine: Routine) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Your routine")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            RoutineCard(routine: routine) {
                completeRoutine(routine)
            }
        }
    }

    // MARK: - Overwhelm support

    private var overwhelmButton: some View {
        Button {
            Haptics.soft()
            appState.askCoach("I'm feeling overwhelmed and don't know where to start.")
        } label: {
            Label("I'm overwhelmed", systemImage: "wind")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.xs)
        }
        .buttonStyle(.glass)
        .tint(Theme.accent)
        .accessibilityHint("Talk it through with your coach")
    }

    // MARK: - Empty state

    private var emptyState: some View {
        ContentUnavailableView {
            Label("A clear, quiet start", systemImage: "leaf")
        } description: {
            Text("Nothing here yet, and that's okay. When your head feels full, do a brain dump and we'll find your next tiny step together.")
        } actions: {
            GlassPrimaryButton("Start a brain dump", systemImage: "brain.head.profile") {
                appState.presentingBrainDump = true
            }
        }
    }

    // MARK: - Actions

    private func focusMinutes(for task: TaskItem) -> Int {
        max(5, min(25, task.estimatedMinutes))
    }

    private func firstOpenStep(of task: TaskItem) -> TaskStep? {
        task.steps
            .sorted { $0.order < $1.order }
            .first { !$0.isDone }
    }

    private func startFocus(for task: TaskItem, step: TaskStep?) {
        appState.startFocus(
            FocusPreset(
                taskTitle: task.title,
                stepTitle: step?.title,
                minutes: focusMinutes(for: task),
                taskID: task.id
            )
        )
    }

    private func toggle(_ task: TaskItem) {
        task.isDone.toggle()
        Haptics.success()
        try? modelContext.save()
    }

    private func completeRoutine(_ routine: Routine) {
        routine.lastCompletedAt = .now
        try? modelContext.save()
        appState.log(.routineAttempted)
    }
}

// MARK: - Previews

#Preview("Light") {
    TodayView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    TodayView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    TodayView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    TodayView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
