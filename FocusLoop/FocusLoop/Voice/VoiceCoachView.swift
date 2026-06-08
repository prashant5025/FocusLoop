import SwiftUI

/// Full-screen, calm voice coach. Tap to talk, tap to send; the coach replies out loud.
struct VoiceCoachView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var controller: VoiceCoachController?
    @State private var pulse = false

    private var phase: VoiceCoachController.Phase { controller?.phase ?? .idle }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()

            VStack(spacing: Theme.Spacing.xl) {
                header
                Spacer(minLength: 0)
                transcriptArea
                Spacer(minLength: 0)
                micButton
                hint
            }
            .padding(Theme.Spacing.xl)
        }
        .task { await setup() }
        .onDisappear { controller?.teardown() }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            Label("Voice coach", systemImage: "waveform")
                .font(.headline)
                .foregroundStyle(Theme.accent)
            Spacer()
            Button {
                controller?.teardown()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .padding(10)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Close voice coach")
        }
    }

    // MARK: Transcript / reply

    @ViewBuilder
    private var transcriptArea: some View {
        VStack(spacing: Theme.Spacing.l) {
            if phase == .unavailable {
                unavailableView
            } else if let controller, !controller.lastReply.isEmpty,
                      phase == .speaking || phase == .idle {
                replyBubble(controller.lastReply, isSafety: controller.lastReplyIsSafety)
            }

            if let controller, !controller.liveTranscript.isEmpty {
                Text(controller.liveTranscript)
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }

            if let message = controller?.errorMessage {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func replyBubble(_ text: String, isSafety: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if isSafety {
                Label("Support", systemImage: "lifepreserver")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.pink)
            }
            Text(text)
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard(fill: isSafety ? Color.pink.opacity(0.12)
                                    : Color(.secondarySystemGroupedBackground))
        .accessibilityLabel(isSafety ? "Support message from coach: \(text)" : "Coach said: \(text)")
    }

    private var unavailableView: some View {
        VStack(spacing: Theme.Spacing.m) {
            Image(systemName: "mic.slash")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("Microphone or speech access is off.")
                .font(.headline)
            Text("Turn them on in Settings to talk with the coach. You can always type instead.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Mic button

    private var micButton: some View {
        Button {
            handleMicTap()
        } label: {
            ZStack {
                if phase == .listening {
                    Circle()
                        .fill(Theme.accent.opacity(0.18))
                        .frame(width: 160, height: 160)
                        .scaleEffect(pulse ? 1.15 : 0.9)
                }
                Image(systemName: micSymbol)
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 110, height: 110)
                    .background(Theme.accent, in: Circle())
            }
            .frame(height: 170)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(phase == .thinking || phase == .unavailable)
        .accessibilityLabel(micAccessibilityLabel)
        .onChange(of: phase) { _, newValue in
            guard !reduceMotion else { pulse = false; return }
            if newValue == .listening {
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            } else {
                pulse = false
            }
        }
    }

    private var micSymbol: String {
        switch phase {
        case .listening: "stop.fill"
        case .thinking: "ellipsis"
        case .speaking: "speaker.wave.2.fill"
        default: "mic.fill"
        }
    }

    private var micAccessibilityLabel: String {
        switch phase {
        case .listening: "Stop and send"
        case .thinking: "Thinking"
        case .speaking: "Speaking. Tap to interrupt"
        case .unavailable: "Microphone unavailable"
        case .idle: "Start talking"
        }
    }

    // MARK: Hint

    private var hint: some View {
        Text(hintText)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
    }

    private var hintText: String {
        switch phase {
        case .idle: "Tap the mic and say what's on your mind."
        case .listening: "Listening… tap again when you're done."
        case .thinking: "Thinking it through…"
        case .speaking: "Tap to stop listening."
        case .unavailable: "Voice needs microphone access."
        }
    }

    // MARK: Actions

    private func setup() async {
        if controller == nil {
            let c = VoiceCoachController(backend: appState.backend, userId: appState.userId)
            c.modelContext = modelContext
            controller = c
        }
        _ = await controller?.requestAuthorization()
    }

    private func handleMicTap() {
        Haptics.tap()
        switch phase {
        case .speaking: controller?.stopSpeaking()
        default: controller?.toggleListening()
        }
    }
}

#Preview("Voice coach") {
    VoiceCoachView()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
