import Foundation

/// A tiny snapshot of the user's current "next tiny action", shared with the widget via the
/// App Group. We deliberately share a lightweight snapshot (not the whole SwiftData store) so the
/// widget stays simple and robust.
struct NextActionSnapshot: Codable, Hashable {
    var actionText: String
    var taskTitle: String?
    var estimatedMinutes: Int?
    var updatedAt: Date
}

/// App Group-backed storage shared between the app and the widget extension.
enum SharedStore {
    static let appGroup = "group.com.prashantsingh.focusloop"
    private static let nextActionKey = "widget.nextAction"

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func writeNextAction(_ snapshot: NextActionSnapshot?) {
        guard let defaults else { return }
        if let snapshot, let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: nextActionKey)
        } else {
            defaults.removeObject(forKey: nextActionKey)
        }
    }

    static func readNextAction() -> NextActionSnapshot? {
        guard let defaults, let data = defaults.data(forKey: nextActionKey) else { return nil }
        return try? JSONDecoder().decode(NextActionSnapshot.self, from: data)
    }
}
