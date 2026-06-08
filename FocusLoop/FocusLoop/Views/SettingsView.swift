import SwiftUI
import SwiftData

/// Pushed from Today. A calm, plain List/Form of preferences, privacy, and data controls.
/// No NavigationStack here — the presenting view owns navigation.
struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(PremiumStore.self) private var premium
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]

    private let focusOptions = [5, 10, 15, 25]

    @State private var reminderStatus: String?
    @State private var backendURLText: String = AppConfig.baseURL.absoluteString
    @State private var showingDeleteConfirmation = false
    @State private var dataCleared = false

    var body: some View {
        Form {
            plusSection
            personalizationSection
            aiCoachSection
            remindersSection
            focusSection
            developerSection
            yourDataSection
            aboutSection
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Keep the URL field in sync with any override saved elsewhere.
            backendURLText = AppConfig.baseURL.absoluteString
        }
        .alert("Delete your data?", isPresented: $showingDeleteConfirmation) {
            Button("Delete", role: .destructive) { deleteData() }
            Button("Keep my data", role: .cancel) {}
        } message: {
            Text("This clears your tasks, routines, focus sessions, and coach notes from this device and asks the server to forget you. This can't be undone.")
        }
    }

    // MARK: - Personalization

    private var personalizationSection: some View {
        Section {
            NavigationLink {
                AppearanceSettingsView()
            } label: {
                plusRow("Appearance", systemImage: "paintpalette")
            }
            NavigationLink {
                RemindersSettingsView()
            } label: {
                plusRow("Smart reminders", systemImage: "bell.badge")
            }
        } header: {
            Text("Personalization")
        }
    }

    private func plusRow(_ title: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer()
            if !premium.isPremium {
                Text("Plus")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Theme.accent.opacity(0.18), in: Capsule())
                    .foregroundStyle(Theme.accent)
            }
        }
    }

    // MARK: - FocusLoop Plus

    private var plusSection: some View {
        Section {
            HStack {
                Label("FocusLoop Plus", systemImage: "bolt.heart.fill")
                    .foregroundStyle(premium.isPremium ? Theme.accent : .primary)
                Spacer()
                Text(premium.isPremium ? "Active" : "Free")
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)

            if premium.isPremium {
                Button("Restore purchases") { Task { await premium.restore() } }
            } else {
                Button("Upgrade to Plus") { appState.presentingPaywall = true }
                    .accessibilityHint("Opens the FocusLoop Plus options")
                Button("Restore purchases") { Task { await premium.restore() } }
            }
        } header: {
            Text("Subscription")
        } footer: {
            Text("Plus unlocks unlimited AI breakdowns, premium insights, and themes. The daily next-action loop and crisis support are always free.")
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - AI coach

    private var aiCoachSection: some View {
        Section {
            HStack {
                Text("Status")
                Spacer()
                Text(appState.aiConsentGranted ? "On" : "Off")
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("AI coach status")
            .accessibilityValue(appState.aiConsentGranted ? "On" : "Off")

            Button("Review AI & privacy") {
                appState.presentingConsent = true
            }
            .accessibilityHint("Opens a sheet to review and change your AI choice.")
        } header: {
            Text("AI coach")
        } footer: {
            Text("Loop is here to support you, but it isn't a doctor or therapist and can't replace professional care. If you're in crisis: 988 (US, call/text), 116 123 (UK & ROI Samaritans), or findahelpline.com.")
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Reminders

    private var remindersSection: some View {
        Section("Reminders") {
            Button("Enable reminders") {
                Task {
                    let granted = await NotificationManager.requestAuthorization()
                    reminderStatus = granted
                        ? "Reminders are on. We'll keep them gentle."
                        : "Reminders are off. You can turn them on anytime in iOS Settings."
                }
            }
            .accessibilityHint("Asks iOS for permission to send reminders.")

            if let reminderStatus {
                Text(reminderStatus)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Focus

    @ViewBuilder
    private var focusSection: some View {
        if let profile = profiles.first {
            Section("Focus") {
                Picker("Default focus length", selection: focusBinding(for: profile)) {
                    ForEach(focusOptions, id: \.self) { minutes in
                        Text("\(minutes) min").tag(minutes)
                    }
                }
                .accessibilityHint("Sets the default length for a focus session.")
            }
        }
    }

    private func focusBinding(for profile: UserProfile) -> Binding<Int> {
        Binding(
            get: { focusOptions.contains(profile.preferredFocusMinutes) ? profile.preferredFocusMinutes : 10 },
            set: { newValue in
                profile.preferredFocusMinutes = newValue
                try? context.save()
            }
        )
    }

    // MARK: - Developer

    private var developerSection: some View {
        Section {
            TextField("Backend URL", text: $backendURLText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .accessibilityLabel("Backend URL")

            Button("Save") {
                AppConfig.setBaseURLOverride(backendURLText)
                backendURLText = AppConfig.baseURL.absoluteString
            }

            Button("Reset to default") {
                AppConfig.setBaseURLOverride(nil)
                backendURLText = AppConfig.baseURL.absoluteString
            }
        } header: {
            Text("Developer")
        } footer: {
            Text("Point the app at a different backend. Leave this alone unless you know you need to.")
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Your data

    private var yourDataSection: some View {
        Section {
            Button("Delete my data", role: .destructive) {
                showingDeleteConfirmation = true
            }
            .accessibilityHint("Removes your data from this device and asks the server to forget you.")

            if dataCleared {
                Text("Your data has been cleared. A fresh start whenever you're ready.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("Your data")
        }
    }

    private func deleteData() {
        Task {
            try? await appState.backend.deleteUserData(userId: appState.userId)
        }
        try? context.delete(model: TaskItem.self)
        try? context.delete(model: TaskStep.self)
        try? context.delete(model: Routine.self)
        try? context.delete(model: FocusSession.self)
        try? context.delete(model: CoachMessage.self)
        profiles.first?.aiConsentGranted = false
        try? context.save()
        appState.aiConsentGranted = false
        dataCleared = true
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            HStack {
                Text("Version")
                Spacer()
                Text(appVersion)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("App version")
            .accessibilityValue(appVersion)

            Text("FocusLoop turns overwhelm into one small next step. Go at your own pace — you're doing great.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"
    }
}

// MARK: - Previews

#Preview("Light") {
    NavigationStack {
        SettingsView()
    }
    .environment(AppState(backend: MockBackendService()))
    .environment(PremiumStore())
    .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    NavigationStack {
        SettingsView()
    }
    .environment(AppState(backend: MockBackendService()))
    .environment(PremiumStore())
    .modelContainer(SampleData.previewContainer())
    .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    NavigationStack {
        SettingsView()
    }
    .environment(AppState(backend: MockBackendService()))
    .environment(PremiumStore())
    .modelContainer(SampleData.previewContainer())
    .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    NavigationStack {
        SettingsView()
    }
    .environment(AppState(backend: MockBackendService()))
    .environment(PremiumStore())
    .modelContainer(SampleData.previewContainer())
}
