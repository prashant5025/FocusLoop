import SwiftUI

/// Energy required for a task/step. Drives the calm "energy-aware" planning language.
enum EnergyLevel: String, Codable, CaseIterable, Identifiable, Hashable {
    case low, medium, high
    var id: String { rawValue }

    var label: String {
        switch self {
        case .low: "Low energy"
        case .medium: "Medium energy"
        case .high: "High energy"
        }
    }

    var shortLabel: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .low: "battery.25percent"
        case .medium: "battery.50percent"
        case .high: "battery.100percent"
        }
    }

    var tint: Color {
        switch self {
        case .low: .teal
        case .medium: .orange
        case .high: .pink
        }
    }
}

/// Where a task happens — used for gentle context grouping.
enum TaskContext: String, Codable, CaseIterable, Identifiable, Hashable {
    case home, work, school, errand, digital, other
    var id: String { rawValue }

    var label: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .home: "house"
        case .work: "briefcase"
        case .school: "graduationcap"
        case .errand: "bag"
        case .digital: "laptopcomputer"
        case .other: "circle.grid.2x2"
        }
    }
}

/// Plan triage buckets shown on the Plan screen.
enum PlanBucket: String, Codable, CaseIterable, Identifiable, Hashable {
    case doNow, schedule, later, maybeDelete
    var id: String { rawValue }

    var title: String {
        switch self {
        case .doNow: "Do now"
        case .schedule: "Schedule"
        case .later: "Later"
        case .maybeDelete: "Maybe delete"
        }
    }

    var symbol: String {
        switch self {
        case .doNow: "bolt.fill"
        case .schedule: "calendar"
        case .later: "tray.and.arrow.down"
        case .maybeDelete: "archivebox"
        }
    }

    var tint: Color {
        switch self {
        case .doNow: Theme.accent
        case .schedule: .blue
        case .later: .gray
        case .maybeDelete: .secondary
        }
    }
}
