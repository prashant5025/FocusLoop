import SwiftUI
import SwiftData

@main
struct FocusLoopApp: App {
    let container: ModelContainer
    @State private var appState: AppState
    @State private var premium = PremiumStore()

    init() {
        let schema = Schema([
            TaskItem.self, TaskStep.self, Routine.self,
            FocusSession.self, CoachMessage.self, UserProfile.self,
        ])

        #if DEBUG
        // Demo mode (screenshots/QA): seed sample data, skip onboarding, optionally pick a tab.
        if ProcessInfo.processInfo.arguments.contains("-demoSeed") {
            container = SampleData.previewContainer()
            let state = AppState(backend: MockBackendService())
            state.userId = "preview-user"
            state.aiConsentGranted = true
            if let tab = Self.demoTab(from: ProcessInfo.processInfo.arguments) {
                state.selectedTab = tab
            }
            if ProcessInfo.processInfo.arguments.contains("-demoPaywall") {
                state.presentingPaywall = true
            }
            if let accent = Self.demoAccent(from: ProcessInfo.processInfo.arguments) {
                AppearanceManager.shared.accent = accent
            }
            if ProcessInfo.processInfo.arguments.contains("-demoAppearance") {
                state.presentingAppearanceDemo = true
            }
            if ProcessInfo.processInfo.arguments.contains("-demoReminders") {
                state.presentingRemindersDemo = true
            }
            if ProcessInfo.processInfo.arguments.contains("-demoMovement") {
                HealthService.shared.demoMode = true
                state.presentingMovementDemo = true
            }
            if ProcessInfo.processInfo.arguments.contains("-demoVoice") {
                state.presentingVoiceCoach = true
            }
            _appState = State(initialValue: state)
            return
        }
        #endif

        do {
            container = try ModelContainer(for: schema)
        } catch {
            // Fall back to in-memory so the app still launches if the store is unreadable.
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            container = try! ModelContainer(for: schema, configurations: [config])
        }
        _appState = State(initialValue: AppState(backend: BackendClient()))
    }

    #if DEBUG
    private static func demoTab(from args: [String]) -> AppTab? {
        guard let i = args.firstIndex(of: "-demoTab"), args.indices.contains(i + 1) else {
            return nil
        }
        switch args[i + 1] {
        case "today": return .today
        case "plan": return .plan
        case "focus": return .focus
        case "coach": return .coach
        case "insights": return .insights
        default: return nil
        }
    }

    private static func demoAccent(from args: [String]) -> AppearanceManager.Accent? {
        guard let i = args.firstIndex(of: "-demoAccent"), args.indices.contains(i + 1) else {
            return nil
        }
        return AppearanceManager.Accent(rawValue: args[i + 1])
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootBootstrapView()
                .environment(appState)
                .environment(premium)
                .tint(AppearanceManager.shared.accentColor)
                .preferredColorScheme(AppearanceManager.shared.colorScheme)
                .fontDesign(AppearanceManager.shared.fontDesign)
                .task {
                    await premium.load()
                    appState.isPremium = premium.isPremium
                    appState.entitlementJWS = premium.entitlementJWS
                }
                .onChange(of: premium.isPremium) { _, newValue in
                    appState.isPremium = newValue
                    appState.entitlementJWS = premium.entitlementJWS
                }
                #if DEBUG
                .task {
                    // QA hook: schedule the smart reminders and record the pending IDs to the
                    // App Group, so a headless test can confirm scheduling actually happened.
                    guard ProcessInfo.processInfo.arguments.contains("-demoScheduleNudge") else { return }
                    await NotificationManager.scheduleDailyNudge(hour: 9, minute: 0)
                    await NotificationManager.scheduleWindDown(after: 300, taskTitle: "Reply to landlord")
                    try? await Task.sleep(for: .seconds(1))
                    let pending = await NotificationManager.pendingIdentifiers()
                    SharedStore.defaults?.set(pending, forKey: "debug.pendingNotifs")
                }
                #endif
        }
        .modelContainer(container)
    }
}

/// Ensures a `UserProfile` exists, keeps `AppState` in sync, and routes to onboarding vs. the
/// main tabs.
struct RootBootstrapView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query private var profiles: [UserProfile]

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        Group {
            if let profile, profile.onboardingComplete {
                RootTabView()
                    .task { syncAndSeed(profile) }
            } else {
                OnboardingView()
            }
        }
        .task { ensureProfile() }
    }

    private func ensureProfile() {
        guard profiles.isEmpty else {
            if let profile { sync(profile) }
            return
        }
        let new = UserProfile(userId: UUID().uuidString)
        context.insert(new)
        try? context.save()
        sync(new)
    }

    private func sync(_ profile: UserProfile) {
        appState.userId = profile.userId
        appState.aiConsentGranted = profile.aiConsentGranted
    }

    private func syncAndSeed(_ profile: UserProfile) {
        sync(profile)
        appState.log(.appOpened)
    }
}
