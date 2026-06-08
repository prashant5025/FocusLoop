import Foundation

/// In-memory mock used by previews and offline development. Mirrors the backend's deterministic
/// mock behaviour (including crisis handling) so safety states are visible in previews.
struct MockBackendService: BackendServicing {
    var simulateDelay: Bool = false

    private static let crisisTerms = [
        "kill myself", "want to die", "suicide", "suicidal", "self harm",
        "self-harm", "hurt myself", "end my life", "no reason to live",
    ]
    static let crisisResources = """
    It sounds like you're carrying something really heavy right now, and I'm glad you said \
    something. You deserve support from a person who can be with you. If you might be in danger, \
    please reach out now:

    • US: call or text 988 (Suicide & Crisis Lifeline), or 911 for immediate danger
    • UK & ROI: 116 123 (Samaritans)
    • Anywhere: findahelpline.com

    You don't have to handle this alone.
    """

    private func pause() async {
        guard simulateDelay else { return }
        try? await Task.sleep(for: .milliseconds(450))
    }

    private func isCrisis(_ text: String) -> Bool {
        let low = text.lowercased()
        return Self.crisisTerms.contains { low.contains($0) }
    }

    private func chunks(_ text: String) -> [String] {
        text
            .components(separatedBy: CharacterSet(charactersIn: "\n;,•."))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    func health() async throws -> HealthDTO {
        HealthDTO(status: "ok", aiConfigured: false)
    }

    func breakdown(brainDump: String, context: TaskContext?, energy: EnergyLevel?,
                   userId: String, isPremium: Bool,
                   entitlementJWS: String?) async throws -> BreakdownResponseDTO {
        await pause()
        if isCrisis(brainDump) {
            let bd = BreakdownDTO(
                summary: "Let's keep things gentle for a moment.",
                nextTinyAction: "Take one slow breath, and consider reaching out to someone you trust.",
                estimatedTotalMinutes: 5, suggestedFocusMinutes: 5,
                steps: [BreakdownStepDTO(title: "Take one slow breath", estimatedMinutes: 1,
                                         energyLevel: .low, context: .home)],
                reminderSuggestions: [], safetyNote: Self.crisisResources)
            return BreakdownResponseDTO(breakdown: bd, flagged: true,
                                        safetyMessage: Self.crisisResources)
        }
        let parts = chunks(brainDump).isEmpty ? [brainDump] : chunks(brainDump)
        let steps = parts.prefix(8).enumerated().map { idx, part in
            BreakdownStepDTO(title: part,
                             estimatedMinutes: part.count < 40 ? 5 : 10,
                             energyLevel: idx == 0 ? .low : (energy ?? .medium),
                             context: context ?? .other)
        }
        let total = steps.reduce(0) { $0 + $1.estimatedMinutes }
        let focus = total <= 10 ? 5 : (total <= 20 ? 10 : (total <= 40 ? 15 : 25))
        let bd = BreakdownDTO(
            summary: "Here's a calm way through this. Small steps, no rush.",
            nextTinyAction: "Just start: \(steps.first?.title.lowercased() ?? "one tiny thing")",
            estimatedTotalMinutes: total, suggestedFocusMinutes: focus,
            steps: Array(steps),
            reminderSuggestions: [ReminderSuggestionDTO(
                title: "Nudge: \(steps.first?.title ?? "first step")",
                suggestedTimeDescription: "in about an hour")],
            safetyNote: "This is a supportive planning aid, not medical advice.")
        return BreakdownResponseDTO(breakdown: bd, flagged: false, safetyMessage: nil)
    }

    func organize(brainDump: String, userId: String, isPremium: Bool,
                  entitlementJWS: String?) async throws -> OrganizeResponseDTO {
        await pause()
        var doNow: [OrganizeItemDTO] = []
        var schedule: [OrganizeItemDTO] = []
        var later: [OrganizeItemDTO] = []
        var maybe: [OrganizeItemDTO] = []
        for part in chunks(brainDump) {
            let low = part.lowercased()
            let item = OrganizeItemDTO(title: part, reason: nil,
                                       estimatedMinutes: nil, energyLevel: nil)
            if ["maybe", "someday", "not sure", "delete"].contains(where: low.contains) {
                maybe.append(item)
            } else if ["schedule", "appointment", "tomorrow", "monday", "deadline", "meeting"]
                .contains(where: low.contains) {
                schedule.append(item)
            } else if ["later", "eventually", "next week"].contains(where: low.contains) {
                later.append(item)
            } else {
                doNow.append(item)
            }
        }
        if doNow.isEmpty, let first = (schedule.first ?? later.first ?? maybe.first) {
            doNow.append(first)
        }
        let groups = OrganizeGroupsDTO(doNow: doNow, schedule: schedule,
                                       later: later, maybeDelete: maybe)
        return OrganizeResponseDTO(groups: groups, flagged: false, safetyMessage: nil)
    }

    func coach(messages: [CoachMessageDTO], userId: String) async throws -> CoachResponseDTO {
        await pause()
        let lastUser = messages.last(where: { $0.role == "user" })?.content ?? ""
        if isCrisis(lastUser) {
            return CoachResponseDTO(reply: Self.crisisResources, flagged: true,
                                    safetyMessage: Self.crisisResources, crisis: true)
        }
        let reply = "Thanks for telling me. Let's make the first step almost silly-small — " +
            "what's the tiniest thing you could do in the next two minutes? " +
            "If today's been rough, we just restart today."
        return CoachResponseDTO(reply: reply, flagged: false, safetyMessage: nil, crisis: false)
    }

    func reflection(_ request: ReflectionRequestDTO) async throws -> ReflectionResponseDTO {
        await pause()
        let text: String
        if request.focusSessions == 0 && request.tasksStarted == 0 {
            text = "This week was quiet — and that's allowed. Every week is a clean start. " +
                "Pick one tiny thing today and let it count."
        } else {
            var parts: [String] = []
            if request.focusSessions > 0 {
                parts.append("You showed up for \(request.focusSessions) focus " +
                    "\(request.focusSessions == 1 ? "session" : "sessions") — that's the brave part.")
            }
            if request.tasksStarted > 0 {
                parts.append("You got \(request.tasksStarted) " +
                    "\(request.tasksStarted == 1 ? "thing" : "things") going, and starting is the win.")
            }
            if request.totalFocusMinutes > 0 {
                parts.append("That's \(request.totalFocusMinutes) minutes of choosing to begin.")
            }
            parts.append("Be gentle with the rest — you can always restart today.")
            text = parts.joined(separator: " ")
        }
        return ReflectionResponseDTO(reflection: text, flagged: false, safetyMessage: nil)
    }

    func recordConsent(granted: Bool, userId: String) async throws {}
    func deleteUserData(userId: String) async throws {}
    func logEvent(_ event: AnalyticsEvent, userId: String) async {}
}
