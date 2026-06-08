import Foundation
import SwiftData

/// Mock data so every screen renders beautifully in previews and on first run.
enum SampleData {
    static func tasks() -> [TaskItem] {
        let email = TaskItem(
            title: "Reply to landlord about the lease",
            notes: "They asked two questions in the email.",
            estimatedMinutes: 15, energy: .medium, context: .digital, priorityRank: 0
        )
        email.steps = [
            TaskStep(title: "Open the email and read it once", estimatedMinutes: 2,
                     energy: .low, context: .digital, order: 0),
            TaskStep(title: "Jot the two answers in a note", estimatedMinutes: 5,
                     energy: .medium, context: .digital, order: 1),
            TaskStep(title: "Write the reply and send", estimatedMinutes: 8,
                     energy: .medium, context: .digital, order: 2),
        ]

        let kitchen = TaskItem(
            title: "Tidy the kitchen",
            estimatedMinutes: 20, energy: .low, context: .home, priorityRank: 1
        )
        kitchen.steps = [
            TaskStep(title: "Put one dish in the dishwasher", estimatedMinutes: 2,
                     energy: .low, context: .home, order: 0),
            TaskStep(title: "Wipe one counter", estimatedMinutes: 5, energy: .low,
                     context: .home, order: 1),
        ]

        let dentist = TaskItem(
            title: "Book a dentist appointment",
            estimatedMinutes: 10, energy: .medium, context: .errand, priorityRank: 2
        )

        let report = TaskItem(
            title: "Start the quarterly report",
            estimatedMinutes: 90, energy: .high, context: .work, priorityRank: 3
        )

        let done = TaskItem(
            title: "Refill water bottle",
            isDone: true, estimatedMinutes: 2, energy: .low, context: .home, priorityRank: 4
        )

        return [email, kitchen, dentist, report, done]
    }

    static func routines() -> [Routine] {
        [
            Routine(name: "Morning reset", symbol: "sunrise",
                    scheduleDescription: "Weekdays, around 8:00",
                    stepTitles: ["Drink water", "Make the bed", "One small stretch"],
                    lastCompletedAt: Calendar.current.date(byAdding: .day, value: -1, to: .now)),
            Routine(name: "Wind down", symbol: "moon.stars",
                    scheduleDescription: "Nightly, around 22:00",
                    stepTitles: ["Phone on charger across the room", "Lay out tomorrow's clothes"]),
        ]
    }

    static func focusSessions() -> [FocusSession] {
        let cal = Calendar.current
        return (0..<9).map { i in
            let day = cal.date(byAdding: .day, value: -i, to: .now)!
            return FocusSession(
                taskTitle: ["Reply to landlord", "Tidy kitchen", "Quarterly report"][i % 3],
                stepTitle: "A tiny step",
                plannedMinutes: [10, 15, 25][i % 3],
                completedMinutes: [10, 12, 25][i % 3],
                startedAt: cal.date(bySettingHour: 9 + (i % 6), minute: 0, second: 0, of: day)!,
                endedAt: day,
                wasCompleted: i % 4 != 0,
                distractionCount: i % 3
            )
        }
    }

    static func coachMessages() -> [CoachMessage] {
        [
            CoachMessage(role: "assistant",
                         content: "Hey, I'm Loop. What's feeling heavy right now? We can shrink it together.",
                         createdAt: Calendar.current.date(byAdding: .minute, value: -6, to: .now)!),
            CoachMessage(role: "user",
                         content: "I have so much to do I can't even start.",
                         createdAt: Calendar.current.date(byAdding: .minute, value: -5, to: .now)!),
            CoachMessage(role: "assistant",
                         content: "Totally fair — that fog is real. Let's pick just one thing and make the first step silly-small. What's nearest to you right now?",
                         createdAt: Calendar.current.date(byAdding: .minute, value: -4, to: .now)!),
        ]
    }

    /// An in-memory container seeded with sample data, for SwiftUI previews.
    @MainActor
    static func previewContainer() -> ModelContainer {
        let schema = Schema([
            TaskItem.self, TaskStep.self, Routine.self,
            FocusSession.self, CoachMessage.self, UserProfile.self,
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])
        let ctx = container.mainContext

        let profile = UserProfile(userId: "preview-user")
        profile.onboardingComplete = true
        profile.aiConsentGranted = true
        ctx.insert(profile)
        tasks().forEach(ctx.insert)
        routines().forEach(ctx.insert)
        focusSessions().forEach(ctx.insert)
        coachMessages().forEach(ctx.insert)

        return container
    }
}
