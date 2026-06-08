import SwiftUI
import SwiftData

/// Premium "smart reminders": a daily next-action nudge and a focus wind-down reminder, both
/// using time-sensitive notifications. Pushed from Settings. Free users see a locked teaser.
struct RemindersSettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(PremiumStore.self) private var premium
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]

    @State private var statusMessage: String?

    private var profile: UserProfile? { profiles.first }
    private var isUnlocked: Bool { premium.isPremium }

    var body: some View {
        Form {
            if !isUnlocked {
                Section { upgradeBanner }
            }

            if let profile {
                Section {
                    Toggle("Daily next-action nudge", isOn: dailyEnabledBinding(profile))
                    if profile.dailyNudgeEnabled {
                        DatePicker("Time", selection: timeBinding(profile),
                                   displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Daily nudge")
                } footer: {
                    Text("A gentle once-a-day reminder to pick one small thing. Time-sensitive, so it can break through Focus.")
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section {
                    Toggle("Focus wind-down reminder", isOn: windDownBinding(profile))
                } header: {
                    Text("During focus")
                } footer: {
                    Text("Near the end of a focus session, a quiet nudge to start wrapping up — handy if you've switched away from the app.")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let statusMessage {
                Section {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .navigationTitle("Smart reminders")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var upgradeBanner: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Label("Reminders are a Plus feature", systemImage: "lock.fill")
                .font(.headline)
                .foregroundStyle(Theme.accent)
            Text("Let FocusLoop nudge you at the right moments — gently, never naggy.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Upgrade to Plus") { appState.presentingPaywall = true }
                .font(.subheadline.weight(.semibold))
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Bindings (gated)

    private func dailyEnabledBinding(_ profile: UserProfile) -> Binding<Bool> {
        Binding(
            get: { profile.dailyNudgeEnabled },
            set: { on in
                guard isUnlocked else { appState.presentingPaywall = true; return }
                profile.dailyNudgeEnabled = on
                try? context.save()
                Task { await applyDailyNudge(profile) }
            }
        )
    }

    private func windDownBinding(_ profile: UserProfile) -> Binding<Bool> {
        Binding(
            get: { profile.windDownRemindersEnabled },
            set: { on in
                guard isUnlocked else { appState.presentingPaywall = true; return }
                profile.windDownRemindersEnabled = on
                try? context.save()
                if on {
                    Task {
                        let ok = await NotificationManager.requestAuthorization()
                        statusMessage = ok
                            ? "Wind-down reminders on."
                            : "Turn on notifications in iOS Settings to use reminders."
                    }
                } else {
                    NotificationManager.cancelWindDown()
                    statusMessage = "Wind-down reminders off."
                }
            }
        )
    }

    private func timeBinding(_ profile: UserProfile) -> Binding<Date> {
        Binding(
            get: {
                var c = DateComponents()
                c.hour = profile.dailyNudgeHour
                c.minute = profile.dailyNudgeMinute
                return Calendar.current.date(from: c) ?? Date()
            },
            set: { newValue in
                guard isUnlocked else { appState.presentingPaywall = true; return }
                let c = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                profile.dailyNudgeHour = c.hour ?? 9
                profile.dailyNudgeMinute = c.minute ?? 0
                try? context.save()
                Task { await applyDailyNudge(profile) }
            }
        )
    }

    @MainActor
    private func applyDailyNudge(_ profile: UserProfile) async {
        if profile.dailyNudgeEnabled {
            let ok = await NotificationManager.requestAuthorization()
            if ok {
                await NotificationManager.scheduleDailyNudge(
                    hour: profile.dailyNudgeHour, minute: profile.dailyNudgeMinute)
                statusMessage = "Daily nudge set for \(timeString(profile))."
            } else {
                statusMessage = "Turn on notifications in iOS Settings to get nudges."
            }
        } else {
            NotificationManager.cancelDailyNudge()
            statusMessage = "Daily nudge off."
        }
    }

    private func timeString(_ profile: UserProfile) -> String {
        var c = DateComponents()
        c.hour = profile.dailyNudgeHour
        c.minute = profile.dailyNudgeMinute
        let date = Calendar.current.date(from: c) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

#Preview("Reminders — Plus") {
    NavigationStack {
        RemindersSettingsView()
    }
    .environment(AppState(backend: MockBackendService()))
    .environment(PremiumStore())
    .modelContainer(SampleData.previewContainer())
}
