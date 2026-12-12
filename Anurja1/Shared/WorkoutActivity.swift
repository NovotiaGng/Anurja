#if os(iOS)
import ActivityKit
import Foundation

/// The live workout on the Lock Screen and in the Dynamic Island.
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var detail: String
    }

    var title: String
    var startDate: Date
}
#endif
