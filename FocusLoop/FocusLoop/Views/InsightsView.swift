import SwiftUI
import SwiftData
import Charts

/// Insights tab — a gentle, no-shame weekly snapshot. Celebrates *starts*, never streaks.
/// All metric values are Strings so the cards stay simple and readable.
struct InsightsView: View {
    @Query private var sessions: [FocusSession]
    @Query private var tasks: [TaskItem]

    @Environment(AppState.self) private var appState
    @Environment(PremiumStore.self) private var premium
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var aiReflection: String?
    @State private var loadingReflection = false
    @State private var reflectionError: String?

    // MARK: - Time window

    private var calendar: Calendar { Calendar.current }

    /// Start of the 7-day window (today plus the previous 6 days), normalized to midnight.
    private var weekStart: Date {
        let startOfToday = calendar.startOfDay(for: .now)
        return calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? startOfToday
    }

    private func isInLast7Days(_ date: Date) -> Bool {
        date >= weekStart
    }

    // MARK: - Derived data

    private var recentSessions: [FocusSession] {
        sessions.filter { isInLast7Days($0.startedAt) }
    }

    /// Tasks you got going this week: anything created in the last 7 days. Starting counts.
    private var recentTasks: [TaskItem] {
        tasks.filter { isInLast7Days($0.createdAt) }
    }

    private var hasAnyData: Bool {
        !sessions.isEmpty || !tasks.isEmpty
    }

    private var focusSessionsStarted: Int { recentSessions.count }

    private var tasksStarted: Int { recentTasks.count }

    private var totalFocusMinutes: Int {
        recentSessions.reduce(0) { $0 + $1.completedMinutes }
    }

    private var totalDistractions: Int {
        recentSessions.reduce(0) { $0 + $1.distractionCount }
    }

    /// Percentage of this week's sessions that ran to completion (0 when there are none).
    private var completionRate: Int {
        guard !recentSessions.isEmpty else { return 0 }
        let completed = recentSessions.filter { $0.wasCompleted }.count
        return Int((Double(completed) / Double(recentSessions.count) * 100).rounded())
    }

    /// Distinct days (this week) on which at least one focus session started.
    private var daysActive: Int {
        Set(recentSessions.map { calendar.startOfDay(for: $0.startedAt) }).count
    }

    /// The hour-of-day bucket with the most sessions, phrased warmly.
    private var bestFocusTime: String {
        guard !recentSessions.isEmpty else { return "—" }
        let hours = recentSessions.map { calendar.component(.hour, from: $0.startedAt) }
        let counts = Dictionary(grouping: hours, by: { $0 }).mapValues(\.count)
        guard let bestHour = counts.max(by: { $0.value < $1.value })?.key else { return "—" }

        switch bestHour {
        case 5..<12: return "Mornings"
        case 12..<17: return "Afternoons"
        case 17..<21: return "Evenings"
        default: return "Late hours"
        }
    }

    /// A short, kind read on what's been getting in the way — framed as something to nudge,
    /// never as a failure.
    private var commonBlocker: String {
        guard !recentSessions.isEmpty else { return "Nothing standing out" }

        let totalDistractions = recentSessions.reduce(0) { $0 + $1.distractionCount }
        let notCompleted = recentSessions.filter { !$0.wasCompleted }.count

        // High distraction load relative to number of sessions.
        if totalDistractions >= recentSessions.count {
            return "Distractions"
        }
        // Many sessions ended before they finished — the hard part is beginning + staying.
        if notCompleted * 2 >= recentSessions.count {
            return "Getting started"
        }
        return "Nothing standing out"
    }

    private var blockerNote: String {
        switch commonBlocker {
        case "Distractions":
            return "A few things pulled your attention away. That's the brain doing its thing — try one tiny step in a quieter spot."
        case "Getting started":
            return "Beginning is the heaviest part. Shrinking the first step even smaller can help next time."
        default:
            return "Nothing's really tripping you up right now. Keep being kind to yourself."
        }
    }

    // MARK: - Chart data

    private struct DayCount: Identifiable {
        let id = UUID()
        let date: Date
        let label: String
        let count: Int
    }

    /// One bucket per day across the 7-day window, oldest first.
    private var dailyCounts: [DayCount] {
        let formatter = DateFormatter()
        formatter.locale = .current
        // Short weekday symbol, e.g. "Mon".
        let symbols = formatter.shortWeekdaySymbols ?? ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

        return (0..<7).compactMap { offset -> DayCount? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let weekdayIndex = calendar.component(.weekday, from: day) - 1
            let label = symbols.indices.contains(weekdayIndex) ? symbols[weekdayIndex] : ""
            let count = recentSessions.filter { calendar.isDate($0.startedAt, inSameDayAs: day) }.count
            return DayCount(date: day, label: label, count: count)
        }
    }

    /// Sessions grouped into parts of the day — the premium "when you focus" chart.
    private struct DayPartCount: Identifiable {
        let id = UUID()
        let label: String
        let count: Int
    }

    private var dayPartCounts: [DayPartCount] {
        func part(for hour: Int) -> String {
            switch hour {
            case 5..<12: "Morning"
            case 12..<17: "Afternoon"
            case 17..<21: "Evening"
            default: "Night"
            }
        }
        let order = ["Morning", "Afternoon", "Evening", "Night"]
        let grouped = Dictionary(grouping: recentSessions) {
            part(for: calendar.component(.hour, from: $0.startedAt))
        }
        return order.map { DayPartCount(label: $0, count: grouped[$0]?.count ?? 0) }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Group {
                if hasAnyData {
                    content
                } else {
                    emptyState
                }
            }
            .navigationTitle("Insights")
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Your week starts here", systemImage: "chart.bar.xaxis")
        } description: {
            Text("Once you start a focus session or jot down a task, you'll see a gentle snapshot of your week. No streaks, no pressure.")
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                metricsGrid
                weeklyChartCard
                blockersCard
                reflectionCard

                if premium.isPremium {
                    dayPartChartCard
                    MovementCard(onConnect: connectHealth)
                    aiReflectionCard
                } else {
                    premiumTeaserCard
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Color(.systemGroupedBackground))
        .task {
            if premium.isPremium && HealthService.shared.authorized {
                await HealthService.shared.loadWeek()
            }
        }
    }

    private func connectHealth() {
        Task {
            if await HealthService.shared.requestAuthorization() {
                await HealthService.shared.loadWeek()
            }
        }
    }

    // MARK: - Metrics grid

    private var metricsGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: Theme.Spacing.l),
                GridItem(.flexible(), spacing: Theme.Spacing.l),
            ],
            spacing: Theme.Spacing.l
        ) {
            InsightMetricCard(
                title: "Focus sessions started",
                value: "\(focusSessionsStarted)",
                caption: "this week — starts count!",
                systemImage: "timer"
            )
            InsightMetricCard(
                title: "Tasks started",
                value: "\(tasksStarted)",
                caption: "this week",
                systemImage: "flag.checkered",
                tint: .orange
            )
            InsightMetricCard(
                title: "Best focus time",
                value: bestFocusTime,
                caption: "when you tend to begin",
                systemImage: "sun.max",
                tint: .yellow
            )
            InsightMetricCard(
                title: "Total focus minutes",
                value: "\(totalFocusMinutes)",
                caption: "this week",
                systemImage: "hourglass",
                tint: .teal
            )
        }
    }

    // MARK: - Weekly chart

    private var weeklyChartCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("This week")
                .font(.headline)

            Text("Focus sessions you started, day by day.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Chart(dailyCounts) { day in
                BarMark(
                    x: .value("Day", day.label),
                    y: .value("Sessions", day.count)
                )
                .foregroundStyle(Theme.accent)
                .cornerRadius(Theme.Spacing.xs)
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3))
            }
            .frame(height: 180)
            .animation(reduceMotion ? nil : .easeInOut, value: focusSessionsStarted)
            .accessibilityLabel("Focus sessions started each day this week")
            .accessibilityValue(chartAccessibilityValue)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    private var chartAccessibilityValue: String {
        dailyCounts
            .map { "\($0.label): \($0.count)" }
            .joined(separator: ", ")
    }

    // MARK: - Blockers

    private var blockersCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Common blockers")
                .font(.headline)

            Text(commonBlocker)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.accent)

            Text(blockerNote)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Common blockers: \(commonBlocker). \(blockerNote)")
    }

    // MARK: - Weekly reflection

    /// Warm, start-celebrating summary. Always offers "Restart today" energy, never shame.
    private var reflectionText: String {
        if focusSessionsStarted == 0 && tasksStarted == 0 {
            return "This week was quiet, and that's okay. Every week is a fresh start — pick one tiny thing today and let it count."
        }

        var lines: [String] = []

        if focusSessionsStarted > 0 {
            let sessionWord = focusSessionsStarted == 1 ? "focus session" : "focus sessions"
            lines.append("You showed up for \(focusSessionsStarted) \(sessionWord) — that's the brave part.")
        }
        if tasksStarted > 0 {
            let taskWord = tasksStarted == 1 ? "task" : "tasks"
            lines.append("You got \(tasksStarted) \(taskWord) going. Starting is the win.")
        }
        if totalFocusMinutes > 0 {
            lines.append("That's \(totalFocusMinutes) minutes of you choosing to begin.")
        }

        lines.append("Whatever today looks like, you can restart it right now.")
        return lines.joined(separator: " ")
    }

    private var reflectionCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Label("Weekly reflection", systemImage: "heart.text.square")
                .font(.headline)
                .labelStyle(.titleAndIcon)

            Text(reflectionText)
                .font(.body)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Weekly reflection. \(reflectionText)")
    }

    // MARK: - Premium: when you focus

    private var dayPartChartCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label("When you focus", systemImage: "clock.badge.checkmark")
                .font(.headline)
                .labelStyle(.titleAndIcon)
            Text("The times of day you tend to begin.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Chart(dayPartCounts) { part in
                BarMark(
                    x: .value("Sessions", part.count),
                    y: .value("Time", part.label)
                )
                .foregroundStyle(Theme.accent)
                .cornerRadius(Theme.Spacing.xs)
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 3))
            }
            .frame(height: 180)
            .animation(reduceMotion ? nil : .easeInOut, value: focusSessionsStarted)
            .accessibilityLabel("Focus sessions by time of day")
            .accessibilityValue(dayPartCounts.map { "\($0.label): \($0.count)" }.joined(separator: ", "))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    // MARK: - Premium: AI weekly reflection

    private var aiReflectionCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label("Reflection from Loop", systemImage: "sparkles")
                .font(.headline)
                .labelStyle(.titleAndIcon)
                .foregroundStyle(Theme.accent)

            if let aiReflection {
                Text(aiReflection)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Loop's reflection. \(aiReflection)")
                Button("Reflect again") { generateReflection() }
                    .font(.subheadline.weight(.medium))
                    .disabled(loadingReflection)
            } else {
                Text("A warm, personal read on your week from your coach — built only from your numbers, never your notes.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                GlassPrimaryButton("Reflect on my week", systemImage: "sparkles",
                                   isLoading: loadingReflection) {
                    generateReflection()
                }
            }

            if let reflectionError {
                Text(reflectionError)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    private func generateReflection() {
        guard appState.canUseAI else {
            appState.presentingConsent = true
            return
        }
        reflectionError = nil
        loadingReflection = true
        let dto = ReflectionRequestDTO(
            userId: appState.userId,
            period: "this week",
            focusSessions: focusSessionsStarted,
            totalFocusMinutes: totalFocusMinutes,
            tasksStarted: tasksStarted,
            bestFocusTime: bestFocusTime,
            distractions: totalDistractions,
            completionRate: completionRate,
            daysActive: daysActive
        )
        Task {
            defer { loadingReflection = false }
            do {
                let response = try await appState.backend.reflection(dto)
                aiReflection = response.reflection
            } catch {
                reflectionError = "Couldn't write a reflection just now. Try again in a moment."
            }
        }
    }

    // MARK: - Premium teaser (free users)

    private var premiumTeaserCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label("Go deeper with Plus", systemImage: "lock.fill")
                .font(.headline)
                .foregroundStyle(Theme.accent)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                teaserRow("clock.badge.checkmark", "See the times of day you focus best")
                teaserRow("figure.walk.motion", "See how movement relates to your focus")
                teaserRow("sparkles", "Get a warm weekly reflection from Loop")
            }

            GlassPrimaryButton("Upgrade to Plus", systemImage: "bolt.heart.fill") {
                appState.presentingPaywall = true
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityHint("Opens the FocusLoop Plus options")
    }

    private func teaserRow(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.accent)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Previews

#Preview("Light") {
    InsightsView()
        .environment(AppState(backend: MockBackendService()))
        .environment(PremiumStore())
        .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    InsightsView()
        .environment(AppState(backend: MockBackendService()))
        .environment(PremiumStore())
        .modelContainer(SampleData.previewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    InsightsView()
        .environment(AppState(backend: MockBackendService()))
        .environment(PremiumStore())
        .modelContainer(SampleData.previewContainer())
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    InsightsView()
        .environment(AppState(backend: MockBackendService()))
        .environment(PremiumStore())
        .modelContainer(SampleData.previewContainer())
}
