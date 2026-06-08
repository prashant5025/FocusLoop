import SwiftUI
import SwiftData

/// Coach tab: a calm, supportive chat. Messages persist locally (SwiftData); the backend
/// only ever sees the rolling message history, never stored task content.
///
/// Glass is used only on the pinned input toolbar (an allowed chrome surface). The bubbles
/// and conversation stay solid + readable.
struct CoachView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \CoachMessage.createdAt, order: .forward) private var messages: [CoachMessage]

    @State private var draft: String = ""
    @State private var sending = false
    @State private var errorMessage: String?
    @State private var showingClearConfirmation = false
    @FocusState private var inputFocused: Bool

    /// Warm starter prompts shown above the input.
    private let quickPrompts: [String] = [
        "I'm overwhelmed",
        "Help me start",
        "Break this down",
        "Just need a nudge"
    ]

    /// Stable id used by the ScrollViewReader to keep the typing indicator at the bottom.
    private let typingIndicatorID = "coach.typingIndicator"

    var body: some View {
        NavigationStack {
            conversation
                .safeAreaInset(edge: .bottom) { inputArea }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Coach")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear", role: .destructive) {
                        showingClearConfirmation = true
                    }
                    .disabled(messages.isEmpty)
                    .accessibilityLabel("Clear conversation")
                    .accessibilityHint("Deletes all messages with the coach")
                }
            }
            .confirmationDialog(
                "Clear this conversation?",
                isPresented: $showingClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear conversation", role: .destructive, action: clearMessages)
                Button("Keep it", role: .cancel) {}
            } message: {
                Text("This starts a fresh chat. It won't change anything else — you can always come back.")
            }
            .onAppear(perform: handleAppear)
            .onChange(of: appState.pendingCoachPrompt) { _, newValue in
                if newValue != nil { handleAppear() }
            }
        }
    }

    // MARK: - Conversation

    @ViewBuilder
    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    if messages.isEmpty {
                        greeting
                            .padding(.top, Theme.Spacing.xl)
                    } else {
                        ForEach(messages) { message in
                            CoachBubble(message: message)
                                .id(message.id)
                        }
                    }

                    if sending {
                        typingIndicator
                            .id(typingIndicatorID)
                    }

                    if let errorMessage {
                        inlineError(errorMessage)
                    }
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, Theme.Spacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) { _, _ in
                scrollToBottom(proxy)
            }
            .onChange(of: sending) { _, isSending in
                if isSending { scrollToBottom(proxy) }
            }
            .onAppear {
                // Jump (no animation) to the newest message when the tab first appears.
                if let lastID = messages.last?.id {
                    proxy.scrollTo(lastID, anchor: .bottom)
                }
            }
        }
    }

    /// Friendly greeting shown when there are no messages yet.
    private var greeting: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Image(systemName: "bubble.left.and.heart.fill")
                .font(.largeTitle)
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)

            Text("Hey, I'm Loop.")
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

            Text("Whatever feels heavy right now, you can put it here. No pressure to be tidy — we'll find one small next step together.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Hey, I'm Loop. Whatever feels heavy right now, you can put it here. We'll find one small next step together.")
    }

    /// Animated typing indicator while awaiting the coach's reply.
    private var typingIndicator: some View {
        HStack(spacing: Theme.Spacing.s) {
            TypingDots(reduceMotion: reduceMotion)
            Text("Loop is thinking…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loop is thinking")
    }

    private func inlineError(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.bubble")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.s)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Couldn't reach the coach. \(text)")
    }

    // MARK: - Input area (quick prompts + glass input bar)

    private var inputArea: some View {
        VStack(spacing: Theme.Spacing.s) {
            quickPromptRow
            inputBar
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.top, Theme.Spacing.s)
        .padding(.bottom, Theme.Spacing.s)
    }

    private var quickPromptRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.s) {
                ForEach(quickPrompts, id: \.self) { prompt in
                    QuickPromptChip(prompt) {
                        send(text: prompt)
                    }
                }
            }
            .padding(.vertical, Theme.Spacing.xs)
        }
        .accessibilityLabel("Quick prompts")
    }

    private var inputBar: some View {
        HStack(spacing: Theme.Spacing.s) {
            Button(action: openVoice) {
                Image(systemName: "waveform")
                    .font(.body.weight(.semibold))
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.glass)
            .tint(Theme.accent)
            .accessibilityLabel("Talk to the coach")
            .accessibilityHint("Opens the hands-free voice coach")

            TextField("Message Loop…", text: $draft, axis: .vertical)
                .font(.body)
                .lineLimit(1...4)
                .textInputAutocapitalization(.sentences)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit { send(text: draft) }
                .padding(.leading, Theme.Spacing.m)
                .accessibilityLabel("Message to the coach")

            Button(action: { send(text: draft) }) {
                Image(systemName: "paperplane.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.glass)
            .tint(Theme.accent)
            .disabled(!canSend)
            .accessibilityLabel("Send message")
            .accessibilityHint(canSend ? "Sends your message to the coach" : "Type a message first")
        }
        .padding(.vertical, Theme.Spacing.xs)
        .padding(.trailing, Theme.Spacing.xs)
        .glassPanel(cornerRadius: Theme.Radius.button, interactive: false)
    }

    // MARK: - Logic

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !sending
    }

    private func handleAppear() {
        guard let prompt = appState.pendingCoachPrompt else { return }
        appState.pendingCoachPrompt = nil
        // Auto-send the handed-off prompt so the user lands mid-conversation, not staring
        // at a prefilled box they have to tap again.
        send(text: prompt)
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        let targetID: AnyHashable? = sending ? typingIndicatorID : messages.last?.id
        guard let targetID else { return }
        if reduceMotion {
            proxy.scrollTo(targetID, anchor: .bottom)
        } else {
            withAnimation(.easeOut(duration: 0.25)) {
                proxy.scrollTo(targetID, anchor: .bottom)
            }
        }
    }

    private func openVoice() {
        Haptics.tap()
        guard appState.isPremium else { appState.presentingPaywall = true; return }
        guard appState.canUseAI else { appState.presentingConsent = true; return }
        appState.presentingVoiceCoach = true
    }

    private func send(text rawText: String) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }

        // AI gate — RootTabView records the decision; the user simply taps again afterward.
        guard appState.canUseAI else {
            appState.presentingConsent = true
            return
        }

        errorMessage = nil
        draft = ""
        inputFocused = false

        let userMessage = CoachMessage(role: "user", content: text)
        modelContext.insert(userMessage)
        try? modelContext.save()

        // Build history including the just-inserted user message.
        var history = messages.map {
            CoachMessageDTO(role: $0.isUser ? "user" : "assistant", content: $0.content)
        }
        if messages.last?.id != userMessage.id {
            history.append(CoachMessageDTO(role: "user", content: text))
        }

        appState.log(.coachMessageSent)
        sending = true

        Task {
            do {
                let response = try await appState.backend.coach(
                    messages: history,
                    userId: appState.userId
                )
                let reply = CoachMessage(
                    role: "assistant",
                    content: response.reply,
                    isSafetyMessage: response.flagged || response.crisis
                )
                modelContext.insert(reply)
                try? modelContext.save()
                if response.crisis {
                    Haptics.soft()
                } else {
                    Haptics.success()
                }
            } catch {
                let gentle = CoachMessage(
                    role: "assistant",
                    content: "I couldn't reach you just now — looks like the connection slipped. Take a breath; you can tap send again whenever you're ready."
                )
                modelContext.insert(gentle)
                try? modelContext.save()
                errorMessage = "Tap send to try again."
            }
            sending = false
        }
    }

    private func clearMessages() {
        for message in messages {
            modelContext.delete(message)
        }
        try? modelContext.save()
        errorMessage = nil
        Haptics.tap()
    }
}

// MARK: - Typing dots

/// Three softly pulsing dots. Animation is gated on Reduce Motion (static dots otherwise).
private struct TypingDots: View {
    let reduceMotion: Bool
    @State private var phase = 0

    private let timer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Theme.accent.opacity(reduceMotion ? 0.5 : (phase == index ? 0.9 : 0.3)))
                    .frame(width: 7, height: 7)
            }
        }
        .onReceive(timer) { _ in
            guard !reduceMotion else { return }
            phase = (phase + 1) % 3
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Previews

#Preview("Light") {
    CoachView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}

#Preview("Dark") {
    CoachView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Large Text") {
    CoachView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("Compact") {
    CoachView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
