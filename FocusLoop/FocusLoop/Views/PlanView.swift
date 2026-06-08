import SwiftUI
import SwiftData

/// The Plan tab. Users empty their head into a brain-dump field, then let the AI sort it into
/// calm triage buckets (Do now / Schedule / Later / Maybe delete). Each suggestion can be added
/// to the task list with one tap. Warm, low-pressure copy throughout — nothing here is a verdict.
struct PlanView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var text: String = ""
    @State private var organizing = false
    @State private var response: OrganizeResponseDTO?
    @State private var errorMessage: String?
    /// Titles already added this session, so the "Add" button can confirm without re-inserting.
    @State private var addedIDs: Set<UUID> = []

    private let placeholder = "Empty your head here… one thing per line."

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    inputSection

                    if let errorMessage {
                        errorBanner(errorMessage)
                    }

                    if let response {
                        resultsSection(response)
                    } else if !organizing {
                        emptyHint
                            .padding(.top, Theme.Spacing.xl)
                    }
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.top, Theme.Spacing.s)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Plan")
        }
    }

    // MARK: - Input

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Brain dump")
                .font(.headline)

            // The editor + organize button sit on an input toolbar surface — an allowed glass
            // surface. The text itself stays solid and fully readable.
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 120)
                        .accessibilityLabel("Brain dump")
                        .accessibilityHint("Type whatever is on your mind, one thing per line.")

                    if text.isEmpty {
                        Text(placeholder)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }

                GlassPrimaryButton(
                    organizing ? "Organizing…" : "Organize with AI",
                    systemImage: organizing ? nil : "wand.and.stars",
                    isLoading: organizing
                ) {
                    organize()
                }
                .disabled(trimmedText.isEmpty)
                .accessibilityHint("Sorts your notes into Do now, Schedule, Later, and Maybe delete.")
            }
            .padding(Theme.Spacing.l)
            .glassPanel(cornerRadius: Theme.Radius.card)
        }
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Error

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            Image(systemName: "exclamationmark.circle")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: - Results

    @ViewBuilder
    private func resultsSection(_ response: OrganizeResponseDTO) -> some View {
        if response.flagged, let safety = response.safetyMessage {
            safetyBanner(safety)
        }

        let buckets = PlanBucket.allCases.filter { !response.groups.items(for: $0).isEmpty }

        if buckets.isEmpty && !response.flagged {
            VStack(spacing: Theme.Spacing.s) {
                Text("Nothing to sort yet")
                    .font(.headline)
                Text("Add a few thoughts above and try again — there's no wrong way to start.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentCard()
        } else {
            ForEach(buckets) { bucket in
                bucketSection(bucket, items: response.groups.items(for: bucket))
            }
        }
    }

    private func safetyBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: "heart.text.square")
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("You're not alone")
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("A gentle note. \(message)")
    }

    private func bucketSection(_ bucket: PlanBucket, items: [OrganizeItemDTO]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: bucket.symbol)
                    .foregroundStyle(bucket.tint)
                    .accessibilityHidden(true)
                Text(bucket.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(bucket.tint)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(bucket.title), \(items.count) \(items.count == 1 ? "item" : "items")")

            ForEach(items) { item in
                itemRow(item, bucket: bucket)
            }
        }
    }

    private func itemRow(_ item: OrganizeItemDTO, bucket: PlanBucket) -> some View {
        let added = addedIDs.contains(item.id)
        return HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(item.title)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                if let reason = item.reason, !reason.isEmpty {
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                addTask(item, bucket: bucket)
            } label: {
                Label(added ? "Added" : "Add", systemImage: added ? "checkmark.circle.fill" : "plus.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .foregroundStyle(added ? Color.secondary : Theme.accent)
            }
            .buttonStyle(.plain)
            .disabled(added)
            .accessibilityLabel(added ? "Added \(item.title)" : "Add \(item.title)")
            .accessibilityHint(added ? "" : "Adds this to your tasks.")
        }
        .contentCard(padding: Theme.Spacing.m)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Empty hint

    private var emptyHint: some View {
        ContentUnavailableView {
            Label("A clearer head, one list at a time", systemImage: "list.bullet.rectangle")
        } description: {
            Text("Jot down whatever's swirling around — then let FocusLoop sort it into Do now, Schedule, Later, and Maybe delete.")
        }
    }

    // MARK: - Actions

    private func organize() {
        guard appState.canUseAI else {
            appState.presentingConsent = true
            return
        }
        let dump = trimmedText
        guard !dump.isEmpty else { return }

        errorMessage = nil
        Task {
            organizing = true
            defer { organizing = false }
            do {
                let resp = try await appState.backend.organize(
                    brainDump: dump, userId: appState.userId, isPremium: appState.isPremium,
                    entitlementJWS: appState.entitlementJWS)
                withAnimationIfAllowed {
                    response = resp
                    addedIDs = []
                }
                appState.log(.planOrganized)
            } catch BackendError.rateLimited {
                appState.presentingPaywall = true
            } catch {
                errorMessage = "We couldn't sort that just now. Take a breath and try again in a moment."
            }
        }
    }

    private func addTask(_ item: OrganizeItemDTO, bucket: PlanBucket) {
        guard !addedIDs.contains(item.id) else { return }
        let task = TaskItem(
            title: item.title,
            estimatedMinutes: item.estimatedMinutes ?? 10,
            bucket: bucket
        )
        modelContext.insert(task)
        try? modelContext.save()
        addedIDs.insert(item.id)
        Haptics.success()
    }

    private func withAnimationIfAllowed(_ changes: () -> Void) {
        if reduceMotion {
            changes()
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { changes() }
        }
    }
}

#Preview("Light") {
    PlanView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    PlanView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    PlanView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    PlanView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
