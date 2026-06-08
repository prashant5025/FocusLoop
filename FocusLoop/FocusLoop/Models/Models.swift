import Foundation
import SwiftData

// All on-device persistence lives here. The backend never stores task/journal content.

@Model
final class TaskItem {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var isDone: Bool = false
    var createdAt: Date = Date()
    var dueAt: Date?
    var estimatedMinutes: Int = 10
    var energyRaw: String = EnergyLevel.medium.rawValue
    var contextRaw: String = TaskContext.other.rawValue
    var bucketRaw: String?
    /// Lower = higher priority. Top-3 on Today are the lowest ranks among not-done tasks.
    var priorityRank: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \TaskStep.task)
    var steps: [TaskStep] = []

    init(
        title: String,
        notes: String = "",
        isDone: Bool = false,
        estimatedMinutes: Int = 10,
        energy: EnergyLevel = .medium,
        context: TaskContext = .other,
        bucket: PlanBucket? = nil,
        priorityRank: Int = 0,
        dueAt: Date? = nil
    ) {
        self.title = title
        self.notes = notes
        self.isDone = isDone
        self.estimatedMinutes = estimatedMinutes
        self.energyRaw = energy.rawValue
        self.contextRaw = context.rawValue
        self.bucketRaw = bucket?.rawValue
        self.priorityRank = priorityRank
        self.dueAt = dueAt
    }

    var energy: EnergyLevel {
        get { EnergyLevel(rawValue: energyRaw) ?? .medium }
        set { energyRaw = newValue.rawValue }
    }
    var context: TaskContext {
        get { TaskContext(rawValue: contextRaw) ?? .other }
        set { contextRaw = newValue.rawValue }
    }
    var bucket: PlanBucket? {
        get { bucketRaw.flatMap(PlanBucket.init(rawValue:)) }
        set { bucketRaw = newValue?.rawValue }
    }
}

@Model
final class TaskStep {
    var id: UUID = UUID()
    var title: String = ""
    var isDone: Bool = false
    var estimatedMinutes: Int = 5
    var energyRaw: String = EnergyLevel.low.rawValue
    var contextRaw: String = TaskContext.other.rawValue
    var order: Int = 0
    var task: TaskItem?

    init(
        title: String,
        isDone: Bool = false,
        estimatedMinutes: Int = 5,
        energy: EnergyLevel = .low,
        context: TaskContext = .other,
        order: Int = 0
    ) {
        self.title = title
        self.isDone = isDone
        self.estimatedMinutes = estimatedMinutes
        self.energyRaw = energy.rawValue
        self.contextRaw = context.rawValue
        self.order = order
    }

    var energy: EnergyLevel {
        get { EnergyLevel(rawValue: energyRaw) ?? .low }
        set { energyRaw = newValue.rawValue }
    }
    var context: TaskContext {
        get { TaskContext(rawValue: contextRaw) ?? .other }
        set { contextRaw = newValue.rawValue }
    }
}

@Model
final class Routine {
    var id: UUID = UUID()
    var name: String = ""
    var symbol: String = "sparkles"
    var scheduleDescription: String = ""
    var isActive: Bool = true
    var stepTitles: [String] = []
    var lastCompletedAt: Date?

    init(
        name: String,
        symbol: String = "sparkles",
        scheduleDescription: String = "",
        isActive: Bool = true,
        stepTitles: [String] = [],
        lastCompletedAt: Date? = nil
    ) {
        self.name = name
        self.symbol = symbol
        self.scheduleDescription = scheduleDescription
        self.isActive = isActive
        self.stepTitles = stepTitles
        self.lastCompletedAt = lastCompletedAt
    }
}

@Model
final class FocusSession {
    var id: UUID = UUID()
    var taskTitle: String = ""
    var stepTitle: String?
    var plannedMinutes: Int = 10
    var completedMinutes: Int = 0
    var startedAt: Date = Date()
    var endedAt: Date?
    var wasCompleted: Bool = false
    var distractionCount: Int = 0

    init(
        taskTitle: String,
        stepTitle: String? = nil,
        plannedMinutes: Int = 10,
        completedMinutes: Int = 0,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        wasCompleted: Bool = false,
        distractionCount: Int = 0
    ) {
        self.taskTitle = taskTitle
        self.stepTitle = stepTitle
        self.plannedMinutes = plannedMinutes
        self.completedMinutes = completedMinutes
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.wasCompleted = wasCompleted
        self.distractionCount = distractionCount
    }
}

@Model
final class CoachMessage {
    var id: UUID = UUID()
    var roleRaw: String = "assistant"
    var content: String = ""
    var createdAt: Date = Date()
    var isSafetyMessage: Bool = false

    init(
        role: String,
        content: String,
        createdAt: Date = Date(),
        isSafetyMessage: Bool = false
    ) {
        self.roleRaw = role
        self.content = content
        self.createdAt = createdAt
        self.isSafetyMessage = isSafetyMessage
    }

    var isUser: Bool { roleRaw == "user" }
}

@Model
final class UserProfile {
    var id: UUID = UUID()
    /// Stable per-install id used for backend consent/analytics/deletion.
    var userId: String = UUID().uuidString
    var aiConsentGranted: Bool = false
    var consentVersion: String?
    var onboardingComplete: Bool = false
    var preferredFocusMinutes: Int = 10
    var createdAt: Date = Date()

    // Smart reminders (premium). Lightweight-migrated by SwiftData (additive defaults).
    var dailyNudgeEnabled: Bool = false
    var dailyNudgeHour: Int = 9
    var dailyNudgeMinute: Int = 0
    var windDownRemindersEnabled: Bool = false

    init(userId: String = UUID().uuidString) {
        self.userId = userId
    }
}
