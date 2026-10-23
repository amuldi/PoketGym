import ActivityKit
import Foundation

/// The rest timer on the Lock Screen and in the Dynamic Island, shared by the app and the widget
/// extension. Only the end time is sent; the system counts down on its own.
struct RestActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var end: Date
        var exerciseName: String
        /// "3세트 다음", shown under the exercise name.
        var nextLabel: String
    }

    var routineName: String
}
