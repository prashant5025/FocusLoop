import ActivityKit
import Foundation

/// Shared between the app (which starts/updates the Live Activity) and the widget extension
/// (which renders it). Must be the same type in both targets, so this file is a member of both.
struct FocusActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// When the session is scheduled to finish (drives the live countdown).
        var endDate: Date
        /// The tiny step the user is focusing on, if any.
        var stepTitle: String?
        var isPaused: Bool
        /// Seconds remaining at the moment of pause (so the paused UI can show a frozen time).
        var pausedRemaining: TimeInterval?
    }

    /// The task title — fixed for the lifetime of the activity.
    var taskTitle: String
}
