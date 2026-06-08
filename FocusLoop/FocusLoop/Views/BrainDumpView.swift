import SwiftUI
import SwiftData

/// A calm, spacious place to empty your head. Type freely, then either let AI break it
/// into tiny steps or simply save it as a single task — no pressure either way.
///
/// Presented as a sheet, so it owns its own `NavigationStack` and pushes
/// `TaskBreakdownView` via `.navigationDestination`.
struct BrainDumpView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The free-form text the user is dumping.
    @State private var text = ""
    /// True while the AI breakdown request is in flight.
    @State private var working = false
    /// A gentle, inline error message (nil when there's nothing to show).
    @State private var errorMessage: String?
    /// Set when a breakdown succeeds; drives navigation to `TaskBreakdownView`.
    @State private var result: BreakdownResult?

    @FocusState private var editorFocused: Bool

    /// Wraps a successful breakdown so it can drive `.navigationDestination(item:)`.
    private struct BreakdownResult: Identifiable, Hashable {
        let id = UUID()
        let response: BreakdownResponseDTO
        let sourceTitle: String
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isEmpty: Bool { trimmedText.isEmpty }

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.l) {
                editor

                if let errorMessage {
                    errorBanner(errorMessage)
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.m)
            .navigationTitle("Brain dump")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityHint("Closes this without saving")
                }
            }
            .safeAreaInset(edge: .bottom) {
                actionBar
            }
            .navigationDestination(item: $result) { result in
                TaskBreakdownView(response: result.response, sourceTitle: result.sourceTitle)
            }
            .overlay {
                if working {
                    workingOverlay
                }
            }
            .onAppear { editorFocused = true }
        }
    }

    // MARK: - Editor

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            // Placeholder, shown only when empty.
            if isEmpty {
                Text("What's on your mind?")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.s)
                    .padding(.leading, Theme.Spacing.xs)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            TextEditor(text: $text)
                .font(.title3)
                .scrollContentBackground(.hidden)
                .focused($editorFocused)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Brain dump")
                .accessibilityHint("Type whatever is on your mind. You can break it into steps or save it as one task.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(Theme.Spacing.s)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Error banner

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            Image(systemName: "exclamationmark.bubble")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: - Action bar (glass is allowed here)

    private var actionBar: some View {
        VStack(spacing: Theme.Spacing.m) {
            GlassPrimaryButton("Break it down", systemImage: "wand.and.stars", isLoading: working) {
                breakItDown()
            }
            .disabled(isEmpty)

            Button {
                saveAsTask()
            } label: {
                Text("Just save as task")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.m)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.glass)
            .tint(Theme.accent)
            .disabled(isEmpty || working)
            .accessibilityLabel("Just save as task")
            .accessibilityHint("Saves your note as a single task without using AI")
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.top, Theme.Spacing.m)
        .padding(.bottom, Theme.Spacing.s)
    }

    // MARK: - Working overlay

    private var workingOverlay: some View {
        ZStack {
            Color(.systemBackground).opacity(0.5)
                .ignoresSafeArea()
            VStack(spacing: Theme.Spacing.m) {
                ProgressView()
                    .controlSize(.large)
                Text("Breaking it into small steps…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.Spacing.xl)
            .glassPanel(cornerRadius: Theme.Radius.card, interactive: false)
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Breaking it into small steps")
    }

    // MARK: - Actions

    private func breakItDown() {
        guard !isEmpty else { return }

        // AI gate: route to consent before any backend AI call.
        guard appState.canUseAI else {
            appState.presentingConsent = true
            return
        }

        editorFocused = false
        errorMessage = nil
        let dump = trimmedText
        let title = shortTitle(dump)

        Task {
            working = true
            defer { working = false }
            do {
                let response = try await appState.backend.breakdown(
                    brainDump: dump,
                    context: nil,
                    energy: nil,
                    userId: appState.userId,
                    isPremium: appState.isPremium,
                    entitlementJWS: appState.entitlementJWS
                )
                result = BreakdownResult(response: response, sourceTitle: title)
            } catch BackendError.rateLimited {
                // Dismiss this sheet first, then present the paywall (avoids a double-sheet clash).
                dismiss()
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    appState.presentingPaywall = true
                }
            } catch {
                errorMessage = "We couldn't break this down just now. Your note is safe — try again, or just save it as a task."
            }
        }
    }

    private func saveAsTask() {
        guard !isEmpty else { return }
        let task = TaskItem(title: shortTitle(trimmedText))
        modelContext.insert(task)
        try? modelContext.save()
        Haptics.success()
        dismiss()
    }

    /// First line / first ~60 characters, trimmed — a friendly title for the saved task.
    private func shortTitle(_ raw: String) -> String {
        let firstLine = raw
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init) ?? raw
        let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 60 else { return trimmed }
        let clipped = trimmed.prefix(60).trimmingCharacters(in: .whitespaces)
        return clipped + "…"
    }
}

// MARK: - Previews

#Preview("Light") {
    BrainDumpView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    BrainDumpView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    BrainDumpView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    BrainDumpView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
