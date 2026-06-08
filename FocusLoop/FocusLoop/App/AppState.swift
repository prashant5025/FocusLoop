import SwiftUI

/// The five primary tabs.
enum AppTab: Int, CaseIterable, Identifiable, Hashable {
    case today, plan, focus, coach, insights
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        case .plan: "Plan"
        case .focus: "Focus"
        case .coach: "Coach"
        case .insights: "Insights"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .plan: "square.stack.3d.up"
        case .focus: "timer"
        case .coach: "bubble.left.and.bubble.right"
        case .insights: "chart.bar"
        }
    }
}

/// A focus session request handed between screens (Today/Plan → Focus tab).
struct FocusPreset: Equatable, Hashable {
    var taskTitle: String
    var stepTitle: String?
    var minutes: Int
    var taskID: UUID?
}

/// App-wide, observable UI state + the shared backend service. Injected via environment.
@MainActor
@Observable
final class AppState {
    var selectedTab: AppTab = .today

    /// Global sheet flags (presented from RootTabView so they work over any tab).
    var presentingBrainDump = false
    var presentingConsent = false
    var presentingPaywall = false
    var presentingVoiceCoach = false
    /// DEBUG-only: present the Appearance screen directly (for QA/screenshots).
    var presentingAppearanceDemo = false
    /// DEBUG-only: present the Reminders screen directly (for QA/screenshots).
    var presentingRemindersDemo = false
    /// DEBUG-only: present the Movement card directly (for QA/screenshots).
    var presentingMovementDemo = false

    /// Mirrors PremiumStore.isPremium so non-Premium code (gating, backend flag) can read it.
    var isPremium = false
    /// Mirrors PremiumStore.entitlementJWS — sent to the backend for server-side verification.
    var entitlementJWS: String?

    /// Cross-screen hand-offs, consumed by the destination tab on appear.
    var pendingFocusPreset: FocusPreset?
    var pendingCoachPrompt: String?

    /// Stable per-install id used for backend consent/analytics/deletion.
    var userId: String = ""
    var aiConsentGranted: Bool = false

    let backend: any BackendServicing

    init(backend: any BackendServicing) {
        self.backend = backend
    }

    /// True only when the user has both a stable id and has granted AI consent.
    var canUseAI: Bool { !userId.isEmpty && aiConsentGranted }

    /// Route to the Focus tab and start a session for the given preset.
    func startFocus(_ preset: FocusPreset) {
        pendingFocusPreset = preset
        selectedTab = .focus
    }

    /// Route to the Coach tab with a prefilled message (e.g. from "I'm overwhelmed").
    func askCoach(_ prompt: String) {
        pendingCoachPrompt = prompt
        selectedTab = .coach
    }

    func log(_ event: AnalyticsEvent) {
        let uid = userId
        guard !uid.isEmpty else { return }
        Task { await backend.logEvent(event, userId: uid) }
    }
}
