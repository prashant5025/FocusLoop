import Foundation
import Speech
import AVFoundation
import SwiftData
import UIKit

/// Hands-free voice coach: on-device speech-to-text → the (already safety-moderated) coach
/// endpoint → on-device text-to-speech. Persists the conversation to the same `CoachMessage`
/// store so the text Coach tab stays in sync.
///
/// (A future upgrade could swap this for OpenAI's Realtime API for true speech-to-speech; that
/// needs an ephemeral-token backend endpoint and on-device testing.)
@MainActor
@Observable
final class VoiceCoachController: NSObject {
    enum Phase: Equatable {
        case idle, listening, thinking, speaking, unavailable
    }

    private(set) var phase: Phase = .idle
    private(set) var liveTranscript = ""
    private(set) var lastReply = ""
    private(set) var lastReplyIsSafety = false
    var errorMessage: String?

    private let backend: any BackendServicing
    private let userId: String
    var modelContext: ModelContext?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let engine = AVAudioEngine()
    private let synthesizer = AVSpeechSynthesizer()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var sessionActive = false
    private var respondTask: Task<Void, Never>?
    private var isTorndown = false
    private(set) var isAuthorized = false

    init(backend: any BackendServicing, userId: String) {
        self.backend = backend
        self.userId = userId
        super.init()
        synthesizer.delegate = self
    }

    var isBusy: Bool { phase == .thinking || phase == .speaking }

    // MARK: Authorization

    @discardableResult
    func requestAuthorization() async -> Bool {
        let speechOK = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
        let micOK = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { c.resume(returning: $0) }
        }
        let ok = speechOK && micOK && (recognizer?.isAvailable ?? false)
        isAuthorized = ok
        if !ok { phase = .unavailable }
        return ok
    }

    private func announce(_ message: String) {
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    // MARK: Listening

    func toggleListening() {
        switch phase {
        case .listening: finishListening()
        case .idle: startListening()
        default: break  // ignore taps while thinking/speaking
        }
    }

    func startListening() {
        guard phase == .idle, isAuthorized else { return }
        errorMessage = nil
        liveTranscript = ""
        synthesizer.stopSpeaking(at: .immediate)

        do {
            try activateSession()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            engine.prepare()
            try engine.start()

            phase = .listening
            announce("Listening.")
            task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
                guard let self else { return }
                if let result {
                    let text = result.bestTranscription.formattedString
                    Task { @MainActor in self.liveTranscript = text }
                }
                if error != nil || (result?.isFinal ?? false) {
                    Task { @MainActor in
                        if self.phase == .listening { self.finishListening() }
                    }
                }
            }
        } catch {
            stopEngine()
            phase = .idle
            errorMessage = "Couldn't start listening. Check microphone access in Settings."
        }
    }

    func finishListening() {
        guard phase == .listening else { return }
        stopEngine()
        let text = liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            phase = .idle
            return
        }
        announce("Heard: \(text). Thinking.")
        phase = .thinking
        respondTask = Task { await respond(to: text) }
    }

    private func stopEngine() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
    }

    // MARK: Respond + speak

    private func respond(to text: String) async {
        // recentHistory() already includes this just-persisted user turn — don't append it twice.
        persist(role: "user", content: text, isSafety: false)
        do {
            let history = recentHistory()
            let response = try await backend.coach(messages: history, userId: userId)
            // The view may have been dismissed (teardown) while we awaited — bail before speaking.
            guard !Task.isCancelled, !isTorndown, phase == .thinking else { return }
            let safety = response.flagged || response.crisis
            persist(role: "assistant", content: response.reply, isSafety: safety)
            lastReply = response.reply
            lastReplyIsSafety = safety
            liveTranscript = ""
            speak(response.reply)
        } catch {
            guard !isTorndown else { return }
            liveTranscript = ""
            lastReply = ""
            lastReplyIsSafety = false
            let msg = "I couldn't reach the coach just now. Tap the mic to try again."
            errorMessage = msg
            speak(msg)  // also say it out loud, for eyes-free use
        }
    }

    private func speak(_ text: String) {
        guard !isTorndown else { return }
        do {
            try activateSession()
        } catch {
            // The reply is already shown as text; just don't get stranded in .speaking.
            phase = .idle
            errorMessage = "Audio is unavailable right now, so I couldn't read that aloud."
            return
        }
        phase = .speaking
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.prefersAssistiveTechnologySettings = false
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
        deactivateSession()
        phase = .idle
    }

    // MARK: Teardown

    func teardown() {
        isTorndown = true
        respondTask?.cancel()
        respondTask = nil
        stopEngine()
        synthesizer.stopSpeaking(at: .immediate)
        deactivateSession()
        phase = .idle
    }

    // MARK: Audio session

    private func activateSession() throws {
        guard !sessionActive else { return }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio,
                                options: [.defaultToSpeaker, .allowBluetoothHFP, .duckOthers])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        sessionActive = true
    }

    private func deactivateSession() {
        guard sessionActive else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        sessionActive = false
    }

    // MARK: Persistence

    private func persist(role: String, content: String, isSafety: Bool) {
        guard let modelContext else { return }
        modelContext.insert(CoachMessage(role: role, content: content, isSafetyMessage: isSafety))
        try? modelContext.save()
    }

    private func recentHistory() -> [CoachMessageDTO] {
        guard let modelContext else { return [] }
        var descriptor = FetchDescriptor<CoachMessage>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 10
        let recent = (try? modelContext.fetch(descriptor))?.reversed() ?? []
        return recent.map { CoachMessageDTO(role: $0.isUser ? "user" : "assistant", content: $0.content) }
    }
}

extension VoiceCoachController: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if self.phase == .speaking { self.phase = .idle }
            self.deactivateSession()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if self.phase == .speaking { self.phase = .idle }
            self.deactivateSession()
        }
    }
}
