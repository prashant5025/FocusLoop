import SwiftUI
import SwiftData

/// Hosts the five tabs. Instead of a system `TabView` (whose iOS 26 Liquid Glass bar can't be
/// fully replaced), all five tabs stay mounted in a `ZStack` — so each keeps its state (e.g. a
/// running focus timer) when you switch — and only the selected one is visible/interactive.
/// The custom Liquid Glass tab bar is added via a bottom safe-area inset, so it's the single
/// bottom bar and its inset propagates into each tab's scroll content. Also owns the global
/// Brain Dump and Consent sheets.
struct RootTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]

    var body: some View {
        @Bindable var appState = appState

        VStack(spacing: 0) {
            ZStack {
                tab(.today) { TodayView() }
                tab(.plan) { PlanView() }
                tab(.focus) { FocusTimerView() }
                tab(.coach) { CoachView() }
                tab(.insights) { InsightsView() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            LiquidGlassTabBar(selection: $appState.selectedTab)
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $appState.presentingBrainDump) {
            BrainDumpView()
        }
        .sheet(isPresented: $appState.presentingConsent) {
            ConsentSheet { granted in
                recordConsent(granted)
            }
        }
        .sheet(isPresented: $appState.presentingPaywall) {
            PaywallView()
        }
        .fullScreenCover(isPresented: $appState.presentingVoiceCoach) {
            VoiceCoachView()
        }
        #if DEBUG
        .sheet(isPresented: $appState.presentingAppearanceDemo) {
            NavigationStack { AppearanceSettingsView() }
        }
        .sheet(isPresented: $appState.presentingRemindersDemo) {
            NavigationStack { RemindersSettingsView() }
        }
        .sheet(isPresented: $appState.presentingMovementDemo) {
            NavigationStack {
                ScrollView { MovementCard(onConnect: {}).padding() }
                    .background(Color(.systemGroupedBackground))
                    .navigationTitle("Movement")
                    .task { await HealthService.shared.loadWeek() }
            }
        }
        #endif
    }

    @ViewBuilder
    private func tab<Content: View>(_ tab: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = appState.selectedTab == tab
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
            .zIndex(isSelected ? 1 : 0)
    }

    private func recordConsent(_ granted: Bool) {
        let profile = profiles.first
        profile?.aiConsentGranted = granted
        profile?.consentVersion = AppConfig.consentVersion
        try? context.save()
        appState.aiConsentGranted = granted
        let uid = appState.userId
        guard !uid.isEmpty else { return }
        Task { try? await appState.backend.recordConsent(granted: granted, userId: uid) }
    }
}

#Preview("Root") {
    RootTabView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
