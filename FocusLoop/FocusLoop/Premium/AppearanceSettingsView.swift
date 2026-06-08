import SwiftUI

/// Premium personalization: accent color, light/dark preference, and a comfortable reading mode.
/// Pushed from Settings. For free users the controls are visible but route to the paywall.
struct AppearanceSettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(PremiumStore.self) private var premium

    private let appearance = AppearanceManager.shared

    private var isUnlocked: Bool { premium.isPremium }

    var body: some View {
        Form {
            if !isUnlocked {
                Section {
                    upgradeBanner
                }
            }

            Section {
                accentGrid
            } header: {
                Text("Accent color")
            }

            Section {
                iconRow
            } header: {
                Text("App icon")
            }

            Section {
                Picker("Appearance", selection: schemeBinding) {
                    ForEach(AppearanceManager.SchemePreference.allCases) { pref in
                        Text(pref.label).tag(pref)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Appearance")
            } footer: {
                Text("“System” follows your iPhone's light/dark setting.")
            }

            Section {
                Toggle("Comfortable reading", isOn: readingBinding)
                Text("Softer, rounded text — easier on the eyes for some.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Text")
            }
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Upgrade banner (free users)

    private var upgradeBanner: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Label("Personalize with Plus", systemImage: "lock.fill")
                .font(.headline)
                .foregroundStyle(Theme.accent)
            Text("Make FocusLoop yours — choose an accent, set light or dark, and soften the text.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Upgrade to Plus") { appState.presentingPaywall = true }
                .font(.subheadline.weight(.semibold))
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Accent grid

    private var accentGrid: some View {
        let columns = [GridItem(.adaptive(minimum: 56), spacing: Theme.Spacing.m)]
        return LazyVGrid(columns: columns, spacing: Theme.Spacing.m) {
            ForEach(AppearanceManager.Accent.allCases) { option in
                accentSwatch(option)
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
    }

    private func accentSwatch(_ option: AppearanceManager.Accent) -> some View {
        let isSelected = appearance.accent == option
        return Button {
            if isUnlocked {
                Haptics.tap()
                appearance.accent = option
            } else {
                appState.presentingPaywall = true
            }
        } label: {
            ZStack {
                Circle()
                    .fill(option.color)
                    .frame(width: 44, height: 44)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .overlay(
                Circle().strokeBorder(isSelected ? Color.primary.opacity(0.6) : .clear, lineWidth: 2)
                    .frame(width: 52, height: 52)
            )
            .frame(width: 56, height: 56)
            .opacity(isUnlocked ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(isUnlocked ? "Sets the accent color" : "Plus feature — opens upgrade")
    }

    // MARK: App icon row

    private var iconRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.l) {
                ForEach(AppearanceManager.AppIcon.allCases) { option in
                    iconChoice(option)
                }
            }
            .padding(.vertical, Theme.Spacing.xs)
        }
    }

    private func iconChoice(_ option: AppearanceManager.AppIcon) -> some View {
        let isSelected = appearance.icon == option
        return Button {
            if isUnlocked {
                Haptics.tap()
                appearance.icon = option
                appearance.applyIcon()
            } else {
                appState.presentingPaywall = true
            }
        } label: {
            VStack(spacing: Theme.Spacing.s) {
                Image(option.previewAsset)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(isSelected ? Theme.accent : .clear, lineWidth: 3)
                    )
                    .opacity(isUnlocked ? 1 : 0.5)
                Text(option.label)
                    .font(.caption)
                    .foregroundStyle(isSelected ? Theme.accent : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.label) app icon")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(isUnlocked ? "Changes the app icon" : "Plus feature — opens upgrade")
    }

    // MARK: Gated bindings

    private var schemeBinding: Binding<AppearanceManager.SchemePreference> {
        Binding(
            get: { appearance.scheme },
            set: { newValue in
                if isUnlocked { appearance.scheme = newValue }
                else { appState.presentingPaywall = true }
            }
        )
    }

    private var readingBinding: Binding<Bool> {
        Binding(
            get: { appearance.comfortableReading },
            set: { newValue in
                if isUnlocked { appearance.comfortableReading = newValue }
                else { appState.presentingPaywall = true }
            }
        )
    }
}

#Preview("Appearance — Plus") {
    NavigationStack {
        AppearanceSettingsView()
    }
    .environment(AppState(backend: MockBackendService()))
    .environment(PremiumStore())
}
