import SwiftUI
import SwiftData

/// First-run experience shown until `onboardingComplete` is set on the user's profile.
/// A calm, paged walkthrough that ends with a clear AI + privacy choice. This is the app
/// root during onboarding, so it brings its own light container — no NavigationStack.
struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var profiles: [UserProfile]

    @State private var step: Step = .welcome

    /// The ordered onboarding steps.
    private enum Step: Int, CaseIterable, Identifiable {
        case welcome, whatItDoes, privacy
        var id: Int { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            pages

            pageIndicator
                .padding(.top, Theme.Spacing.m)

            footer
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.top, Theme.Spacing.l)
                .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Color(.systemGroupedBackground))
        .ignoresSafeArea(.keyboard)
    }

    // MARK: - Paged content

    private var pages: some View {
        TabView(selection: $step) {
            welcomePage.tag(Step.welcome)
            whatItDoesPage.tag(Step.whatItDoes)
            privacyPage.tag(Step.privacy)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        // The page style animates between steps; gate that motion for Reduce Motion.
        .animation(reduceMotion ? nil : .default, value: step)
    }

    // MARK: - Step 1: Welcome

    private var welcomePage: some View {
        OnboardingScaffold {
            VStack(spacing: Theme.Spacing.xl) {
                Spacer(minLength: 0)

                Image(systemName: "sun.max.fill")
                    .font(.system(size: 76))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)

                VStack(spacing: Theme.Spacing.m) {
                    Text("Welcome to FocusLoop")
                        .font(.largeTitle.weight(.bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Turn overwhelm into one clear next action — gently, at your own pace.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Welcome to FocusLoop. Turn overwhelm into one clear next action, gently, at your own pace.")
        }
    }

    // MARK: - Step 2: What it does

    private var whatItDoesPage: some View {
        OnboardingScaffold {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("A few small things")
                        .font(.largeTitle.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Nothing here is a to-do mountain. Just a little help.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    ForEach(highlights) { highlight in
                        HighlightRow(highlight: highlight)
                    }
                }
                .padding(Theme.Spacing.l)
                .contentCard()
            }
            .frame(maxHeight: .infinity, alignment: .center)
            .padding(.horizontal, Theme.Spacing.l)
        }
    }

    private var highlights: [Highlight] {
        [
            Highlight(symbol: "sun.max",
                      title: "Today",
                      detail: "Your one next thing — never the whole list."),
            Highlight(symbol: "square.stack.3d.up",
                      title: "Plan",
                      detail: "Empty your head, let the AI sort it for you."),
            Highlight(symbol: "timer",
                      title: "Focus",
                      detail: "Tiny timed sprints. Start small, stop proud."),
            Highlight(symbol: "bubble.left.and.bubble.right",
                      title: "Coach",
                      detail: "A kind nudge whenever you feel stuck."),
        ]
    }

    // MARK: - Step 3: Privacy + AI consent

    private var privacyPage: some View {
        OnboardingScaffold {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        Image(systemName: "lock.shield")
                            .font(.system(size: 44))
                            .foregroundStyle(Theme.accent)
                            .accessibilityHidden(true)

                        Text("Your stuff stays yours")
                            .font(.largeTitle.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)

                        Text("FocusLoop can use AI to help you plan and find a kind next step. Here's the deal:")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                        ForEach(privacyPoints) { point in
                            PrivacyRow(point: point)
                        }
                    }
                    .padding(Theme.Spacing.l)
                    .contentCard()

                    Text("Loop offers support, not medical advice — it's not a doctor or therapist. You can turn AI on or off, and delete your data, anytime in Settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, Theme.Spacing.l)
            }
        }
    }

    private var privacyPoints: [PrivacyPoint] {
        [
            PrivacyPoint(symbol: "iphone",
                         title: "Tasks & notes stay on device",
                         detail: "Your tasks, plans, and coach notes live only on your iPhone."),
            PrivacyPoint(symbol: "arrow.up.arrow.down.circle",
                         title: "AI text is used, then let go",
                         detail: "What you send for AI help is processed to reply, then discarded — not kept."),
            PrivacyPoint(symbol: "checkmark.shield",
                         title: "A gentle safety check",
                         detail: "A safety check runs on AI replies so they stay supportive and kind."),
            PrivacyPoint(symbol: "trash",
                         title: "Delete anytime",
                         detail: "Clear everything from this device whenever you like."),
        ]
    }

    // MARK: - Footer (page-specific actions)

    @ViewBuilder
    private var footer: some View {
        switch step {
        case .welcome, .whatItDoes:
            GlassPrimaryButton("Continue", systemImage: "arrow.right") {
                advance()
            }
            .accessibilityHint("Goes to the next step.")
        case .privacy:
            VStack(spacing: Theme.Spacing.m) {
                GlassPrimaryButton("Agree & turn on AI", systemImage: "sparkles") {
                    finish(consent: true)
                }
                .accessibilityHint("Turns on AI help and finishes setup.")

                Button("Maybe later") {
                    Haptics.soft()
                    finish(consent: false)
                }
                .font(.headline)
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.s)
                .contentShape(Rectangle())
                .accessibilityHint("Finishes setup with AI off. You can turn it on later in Settings.")
            }
        }
    }

    // MARK: - Page indicator

    private var pageIndicator: some View {
        HStack(spacing: Theme.Spacing.s) {
            ForEach(Step.allCases) { item in
                Capsule()
                    .fill(item == step ? Theme.accent : Color.secondary.opacity(0.3))
                    .frame(width: item == step ? 22 : 8, height: 8)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: step)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \((step.rawValue) + 1) of \(Step.allCases.count)")
    }

    // MARK: - Navigation

    private func advance() {
        Haptics.tap()
        let next = (step.rawValue + 1)
        if let nextStep = Step(rawValue: next) {
            if reduceMotion {
                step = nextStep
            } else {
                withAnimation { step = nextStep }
            }
        }
    }

    // MARK: - Finishing onboarding

    /// Records the AI choice and marks onboarding complete. Setting `onboardingComplete = true`
    /// is what advances the app past onboarding, so it is always set regardless of the choice.
    private func finish(consent: Bool) {
        // Ensure a profile exists.
        let profile: UserProfile
        if let existing = profiles.first {
            profile = existing
        } else {
            let created = UserProfile(userId: UUID().uuidString)
            context.insert(created)
            profile = created
        }

        profile.aiConsentGranted = consent
        profile.consentVersion = AppConfig.consentVersion
        profile.onboardingComplete = true
        try? context.save()

        // Keep app-wide state in sync with the persisted profile.
        appState.userId = profile.userId
        appState.aiConsentGranted = consent

        if consent {
            let uid = profile.userId
            Task { try? await appState.backend.recordConsent(granted: true, userId: uid) }
        }

        if consent {
            Haptics.success()
        }
    }
}

// MARK: - Local helpers

/// Centers a step's content with comfortable vertical breathing room.
private struct OnboardingScaffold<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct Highlight: Identifiable {
    let id = UUID()
    let symbol: String
    let title: String
    let detail: String
}

private struct HighlightRow: View {
    let highlight: Highlight

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.l) {
            Image(systemName: highlight.symbol)
                .font(.title2)
                .foregroundStyle(Theme.accent)
                .frame(width: 32)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(highlight.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(highlight.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(highlight.title). \(highlight.detail)")
    }
}

private struct PrivacyPoint: Identifiable {
    let id = UUID()
    let symbol: String
    let title: String
    let detail: String
}

private struct PrivacyRow: View {
    let point: PrivacyPoint

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.l) {
            Image(systemName: point.symbol)
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(point.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(point.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(point.title). \(point.detail)")
    }
}

// MARK: - Previews

#Preview("Light") {
    OnboardingView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    OnboardingView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    OnboardingView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    OnboardingView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
