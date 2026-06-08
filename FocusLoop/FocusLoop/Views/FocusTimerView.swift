import SwiftUI
import SwiftData
import ActivityKit

/// The Focus tab. Two modes:
/// - **Setup** (no running session): a calm, spacious screen to pick a length and what you're
///   focusing on, then start.
/// - **Active** (session running): a minimal full-screen countdown with gentle controls.
///
/// Can also be routed into with a `FocusPreset` (from Today/Plan). On appear it adopts any
/// `appState.pendingFocusPreset`; otherwise it may auto-start from the init `preset`.
struct FocusTimerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var profiles: [UserProfile]

    private var windDownEnabled: Bool { profiles.first?.windDownRemindersEnabled ?? false }

    /// Optional routed session (e.g. from a deep link / preview).
    let preset: FocusPreset?

    init(preset: FocusPreset? = nil) {
        self.preset = preset
    }

    // MARK: Setup state
    private let lengthOptions = [5, 10, 15, 25]
    @State private var selectedMinutes = 10
    @State private var focusText = ""

    // MARK: Active session state
    /// The active session's plan; non-nil means we're in Active mode.
    @State private var active: ActiveSession?
    @State private var isPaused = false
    @State private var secondsRemaining = 0
    @State private var liveActivity: Activity<FocusActivityAttributes>?
    @State private var distractionCount = 0
    @State private var nudge: String?
    @State private var showCompletion = false
    @State private var showingEndConfirmation = false
    /// Guard so we only auto-start once from the init preset.
    @State private var didConsumeInitPreset = false

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            Group {
                if active == nil {
                    setupMode
                } else {
                    activeMode
                }
            }
            .navigationTitle("Focus")
            .navigationBarTitleDisplayMode(active == nil ? .large : .inline)
            .toolbar(active == nil ? .visible : .hidden, for: .navigationBar)
        }
        .onAppear(perform: handleAppear)
        .onChange(of: appState.pendingFocusPreset) { _, newValue in
            if newValue != nil { handleAppear() }
        }
        .onReceive(ticker) { _ in tick() }
        .sheet(isPresented: $showCompletion) {
            completionSheet
        }
        .confirmationDialog(
            "Stop this focus session?",
            isPresented: $showingEndConfirmation,
            titleVisibility: .visible
        ) {
            Button("Stop — it still counts", role: .destructive) { endEarly() }
            Button("Keep going", role: .cancel) {}
        }
    }

    // MARK: - Setup mode

    private var setupMode: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("One small block of focus.")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Pick a length that feels doable. Starting is the win.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    Text("How long?")
                        .font(.headline)
                    Picker("Focus length in minutes", selection: $selectedMinutes) {
                        ForEach(lengthOptions, id: \.self) { minutes in
                            Text("\(minutes) min").tag(minutes)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityValue("\(selectedMinutes) minutes")
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("What are you focusing on?")
                        .font(.headline)
                    TextField("What are you focusing on?", text: $focusText, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.body)
                        .lineLimit(1...3)
                        .padding(Theme.Spacing.l)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                        .accessibilityLabel("What are you focusing on")
                    Text("Optional — leave it blank for a plain focus session.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                GlassPrimaryButton("Start focus", systemImage: "play.fill") {
                    startSession(
                        taskTitle: trimmedFocusTitle,
                        stepTitle: nil,
                        minutes: selectedMinutes
                    )
                }
                .accessibilityHint("Begins a \(selectedMinutes) minute focus session")
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var trimmedFocusTitle: String {
        let trimmed = focusText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Focus session" : trimmed
    }

    // MARK: - Active mode

    @ViewBuilder
    private var activeMode: some View {
        if let active {
            VStack(spacing: Theme.Spacing.xl) {
                Text(active.taskTitle)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.Spacing.l)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 0)

                FocusTimerRing(
                    progress: progressFraction,
                    timeText: timeText,
                    subtitle: active.stepTitle
                )
                .frame(maxWidth: 320)
                .padding(.horizontal, Theme.Spacing.l)

                if let nudge {
                    Text(nudge)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Theme.Spacing.xl)
                        .transition(reduceMotion ? .identity : .opacity)
                        .accessibilityLabel(nudge)
                }

                Spacer(minLength: 0)

                controls
                    .padding(.horizontal, Theme.Spacing.l)
            }
            .padding(.vertical, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemBackground))
        }
    }

    private var controls: some View {
        VStack(spacing: Theme.Spacing.m) {
            GlassPrimaryButton(
                isPaused ? "Resume" : "Pause",
                systemImage: isPaused ? "play.fill" : "pause.fill"
            ) {
                isPaused.toggle()
                updateLiveActivity()
                if isPaused { NotificationManager.cancelWindDown() } else { scheduleWindDownIfEnabled() }
                Haptics.soft()
            }
            .accessibilityHint(isPaused ? "Resumes the countdown" : "Pauses the countdown")

            HStack(spacing: Theme.Spacing.m) {
                Button {
                    registerDistraction()
                } label: {
                    Label("I got distracted", systemImage: "arrow.uturn.backward")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.glass)
                .tint(Theme.accent)
                .accessibilityHint("Notes a distraction and gently points you back. Your timer keeps running.")

                Button(role: .destructive) {
                    showingEndConfirmation = true
                } label: {
                    Label("End", systemImage: "stop.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.glass)
                .accessibilityHint("Ends this session early and saves your progress.")
            }
        }
    }

    // MARK: - Completion sheet

    private var completionSheet: some View {
        VStack(spacing: Theme.Spacing.xl) {
            Spacer(minLength: 0)

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.s) {
                Text("Nice — you showed up.")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Starting counts. That's the part most people skip.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Theme.Spacing.l)

            Spacer(minLength: 0)

            VStack(spacing: Theme.Spacing.m) {
                GlassPrimaryButton("Done", systemImage: "checkmark") {
                    finishCompleted()
                }
                Button("One more") {
                    repeatSession()
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .accessibilityHint("Starts another session with the same length.")
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .padding(.vertical, Theme.Spacing.xl)
        .presentationDetents([.medium])
        .presentationBackground(.regularMaterial)
        .interactiveDismissDisabled()
    }

    // MARK: - Derived values

    private var totalSeconds: Int { (active?.plannedMinutes ?? selectedMinutes) * 60 }

    private var progressFraction: Double {
        guard totalSeconds > 0 else { return 0 }
        return max(0, min(1, Double(secondsRemaining) / Double(totalSeconds)))
    }

    private var timeText: String {
        let clamped = max(0, secondsRemaining)
        let minutes = clamped / 60
        let seconds = clamped % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private var elapsedMinutes: Int {
        let elapsedSeconds = max(0, totalSeconds - max(0, secondsRemaining))
        // Round up so any time spent counts as at least one minute of showing up.
        return max(0, Int((Double(elapsedSeconds) / 60.0).rounded(.up)))
    }

    // MARK: - Lifecycle

    private func handleAppear() {
        // 1. A pending preset always wins and is consumed immediately.
        if let pending = appState.pendingFocusPreset {
            appState.pendingFocusPreset = nil
            startSession(
                taskTitle: pending.taskTitle,
                stepTitle: pending.stepTitle,
                minutes: pending.minutes
            )
            return
        }
        // 2. Otherwise, if we were routed in with an init preset and nothing is running, auto-start once.
        if !didConsumeInitPreset, active == nil, let preset {
            didConsumeInitPreset = true
            startSession(
                taskTitle: preset.taskTitle,
                stepTitle: preset.stepTitle,
                minutes: preset.minutes
            )
        }
    }

    private func tick() {
        guard active != nil, !isPaused, !showCompletion else { return }
        guard secondsRemaining > 0 else { return }
        secondsRemaining -= 1
        if secondsRemaining <= 0 {
            completeNaturally()
        }
    }

    // MARK: - Actions

    private func startSession(taskTitle: String, stepTitle: String?, minutes: Int) {
        let planned = max(1, minutes)
        // Keep the segmented picker in sync when a routed length matches an option.
        if lengthOptions.contains(minutes) {
            selectedMinutes = minutes
        }
        active = ActiveSession(
            taskTitle: taskTitle,
            stepTitle: stepTitle,
            plannedMinutes: planned,
            startedAt: Date()
        )
        isPaused = false
        distractionCount = 0
        nudge = nil
        showCompletion = false
        secondsRemaining = planned * 60
        appState.log(.focusSessionStarted)
        startLiveActivity(taskTitle: taskTitle, stepTitle: stepTitle, seconds: planned * 60)
        scheduleWindDownIfEnabled()
        Haptics.tap()
    }

    // MARK: - Live Activity

    private func makeContentState() -> FocusActivityAttributes.ContentState {
        let remaining = TimeInterval(max(0, secondsRemaining))
        return FocusActivityAttributes.ContentState(
            endDate: Date().addingTimeInterval(remaining),
            stepTitle: active?.stepTitle,
            isPaused: isPaused,
            pausedRemaining: isPaused ? remaining : nil
        )
    }

    private func startLiveActivity(taskTitle: String, stepTitle: String?, seconds: Int) {
        endLiveActivity()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = FocusActivityAttributes(taskTitle: taskTitle)
        let state = FocusActivityAttributes.ContentState(
            endDate: Date().addingTimeInterval(TimeInterval(max(1, seconds))),
            stepTitle: stepTitle, isPaused: false, pausedRemaining: nil
        )
        liveActivity = try? Activity<FocusActivityAttributes>.request(
            attributes: attributes,
            content: ActivityContent(state: state, staleDate: nil)
        )
    }

    private func updateLiveActivity() {
        guard let liveActivity else { return }
        let state = makeContentState()
        Task { await liveActivity.update(ActivityContent(state: state, staleDate: nil)) }
    }

    private func endLiveActivity() {
        guard let activity = liveActivity else { return }
        liveActivity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    /// Schedule (or refresh) a "wrap up soon" nudge ~2 min before the session ends, if the
    /// premium wind-down preference is on. Cancels when there isn't enough time left.
    private func scheduleWindDownIfEnabled() {
        guard windDownEnabled, secondsRemaining > 130 else {
            NotificationManager.cancelWindDown()
            return
        }
        let lead = TimeInterval(secondsRemaining - 120)
        let title = active?.taskTitle ?? "your focus"
        Task { await NotificationManager.scheduleWindDown(after: lead, taskTitle: title) }
    }

    private func registerDistraction() {
        distractionCount += 1
        let target = active?.stepTitle ?? active?.taskTitle ?? "your focus"
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            nudge = "No worries — come back to: \(target)"
        }
        Haptics.soft()
    }

    private func completeNaturally() {
        isPaused = true
        // Ensure the completion sheet appears in the Focus tab even if the user switched away
        // while the timer ran (all tabs stay mounted).
        appState.selectedTab = .focus
        Haptics.success()
        showCompletion = true
    }

    /// Save a completed session and return to setup.
    private func finishCompleted() {
        guard let active else {
            showCompletion = false
            return
        }
        saveSession(
            from: active,
            wasCompleted: true,
            completedMinutes: active.plannedMinutes
        )
        resetToSetup()
    }

    /// Save the just-finished session, then immediately start an identical one.
    private func repeatSession() {
        guard let active else {
            showCompletion = false
            return
        }
        saveSession(
            from: active,
            wasCompleted: true,
            completedMinutes: active.plannedMinutes
        )
        let taskTitle = active.taskTitle
        let stepTitle = active.stepTitle
        let minutes = active.plannedMinutes
        showCompletion = false
        self.active = nil
        startSession(taskTitle: taskTitle, stepTitle: stepTitle, minutes: minutes)
    }

    /// End early: save with wasCompleted false and elapsed minutes, return to setup.
    private func endEarly() {
        guard let active else { return }
        saveSession(
            from: active,
            wasCompleted: false,
            completedMinutes: elapsedMinutes
        )
        resetToSetup()
    }

    private func resetToSetup() {
        endLiveActivity()
        NotificationManager.cancelWindDown()
        showCompletion = false
        active = nil
        isPaused = false
        nudge = nil
        distractionCount = 0
        secondsRemaining = 0
    }

    private func saveSession(from session: ActiveSession, wasCompleted: Bool, completedMinutes: Int) {
        let record = FocusSession(
            taskTitle: session.taskTitle,
            stepTitle: session.stepTitle,
            plannedMinutes: session.plannedMinutes,
            completedMinutes: completedMinutes,
            startedAt: session.startedAt,
            endedAt: Date(),
            wasCompleted: wasCompleted,
            distractionCount: distractionCount
        )
        modelContext.insert(record)
        try? modelContext.save()
    }

    // MARK: - Local model

    /// A lightweight, in-flight session plan (not persisted until it ends).
    private struct ActiveSession: Equatable {
        let taskTitle: String
        let stepTitle: String?
        let plannedMinutes: Int
        let startedAt: Date
    }
}

// MARK: - Previews

#Preview("Light") {
    FocusTimerView(
        preset: FocusPreset(
            taskTitle: "Reply to landlord",
            stepTitle: "Open the email and read it once",
            minutes: 10,
            taskID: nil
        )
    )
    .environment(AppState(backend: MockBackendService()))
    .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    FocusTimerView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    FocusTimerView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    FocusTimerView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
