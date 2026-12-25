import ActivityKit
import Foundation

/// The workout on the Lock Screen and in the Dynamic Island, shared by the app and the widget
/// extension. Only dates are sent; the system counts on its own. While resting, `restEnd` is set and
/// the countdown takes over the big number; the workout clock goes back to it when the rest is over.
struct RestActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Workout clock start, moved forward on resume so elapsed time excludes pauses.
        var startDate: Date
        /// Set while the workout is paused; the clock freezes.
        var pausedAt: Date?
        /// Set while resting.
        var restEnd: Date?
        var exerciseName: String
        /// "3/4세트", or "완료" when the exercise has no sets left.
        var setLabel: String
        /// What comes after the rest: "3세트 다음".
        var nextLabel: String
    }

    var routineName: String
}
