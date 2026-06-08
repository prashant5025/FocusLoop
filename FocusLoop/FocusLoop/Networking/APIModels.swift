import Foundation

// Codable DTOs mirroring docs/API_CONTRACT.md. JSON uses snake_case; we rely on the
// encoder/decoder key strategy in BackendClient, so properties stay camelCase here.

// MARK: breakdown
struct BreakdownRequestDTO: Encodable {
    let userId: String
    let brainDump: String
    let contextHint: TaskContext?
    let energyHint: EnergyLevel?
    let isPremium: Bool
    let entitlementJws: String?
}

struct BreakdownStepDTO: Codable, Hashable {
    let title: String
    let estimatedMinutes: Int
    let energyLevel: EnergyLevel
    let context: TaskContext
}

struct ReminderSuggestionDTO: Codable, Hashable {
    let title: String
    let suggestedTimeDescription: String
}

struct BreakdownDTO: Codable, Hashable {
    let summary: String
    let nextTinyAction: String
    let estimatedTotalMinutes: Int
    let suggestedFocusMinutes: Int
    let steps: [BreakdownStepDTO]
    let reminderSuggestions: [ReminderSuggestionDTO]
    let safetyNote: String
}

struct BreakdownResponseDTO: Codable {
    let breakdown: BreakdownDTO
    let flagged: Bool
    let safetyMessage: String?
}

// MARK: organize
struct OrganizeRequestDTO: Encodable {
    let userId: String
    let brainDump: String
    let isPremium: Bool
    let entitlementJws: String?
}

struct OrganizeItemDTO: Codable, Hashable, Identifiable {
    /// Stable, unique identity (generated on decode) so two items with the same title don't
    /// collide as ForEach ids.
    let id = UUID()
    let title: String
    let reason: String?
    let estimatedMinutes: Int?
    let energyLevel: String?

    private enum CodingKeys: String, CodingKey {
        case title, reason, estimatedMinutes, energyLevel
    }
}

struct OrganizeGroupsDTO: Codable {
    let doNow: [OrganizeItemDTO]
    let schedule: [OrganizeItemDTO]
    let later: [OrganizeItemDTO]
    let maybeDelete: [OrganizeItemDTO]

    func items(for bucket: PlanBucket) -> [OrganizeItemDTO] {
        switch bucket {
        case .doNow: doNow
        case .schedule: schedule
        case .later: later
        case .maybeDelete: maybeDelete
        }
    }
}

struct OrganizeResponseDTO: Codable {
    let groups: OrganizeGroupsDTO
    let flagged: Bool
    let safetyMessage: String?
}

// MARK: coach
struct CoachMessageDTO: Codable {
    let role: String
    let content: String
}

struct CoachRequestDTO: Encodable {
    let userId: String
    let messages: [CoachMessageDTO]
}

struct CoachResponseDTO: Codable {
    let reply: String
    let flagged: Bool
    let safetyMessage: String?
    let crisis: Bool
}

// MARK: weekly reflection (premium) — aggregate numbers only, never content
struct ReflectionRequestDTO: Encodable {
    let userId: String
    let period: String
    let focusSessions: Int
    let totalFocusMinutes: Int
    let tasksStarted: Int
    let bestFocusTime: String
    let distractions: Int
    let completionRate: Int
    let daysActive: Int
}

struct ReflectionResponseDTO: Codable {
    let reflection: String
    let flagged: Bool
    let safetyMessage: String?
}

// MARK: consent / analytics
struct ConsentRequestDTO: Encodable {
    let userId: String
    let consentType: String
    let granted: Bool
    let version: String
}

struct ConsentResponseDTO: Decodable {
    let ok: Bool
}

struct AnalyticsEventDTO: Encodable {
    let userId: String
    let name: String
}

struct HealthDTO: Decodable {
    let status: String
    let aiConfigured: Bool
}
