#if os(iOS)
import ActivityKit
import Foundation

/// The live workout on the Lock Screen.
nonisolated struct WorkoutActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date, paused: Bool, pausedAt: Double
        var heart: Int?, effort: Int?, distance: String?
        /// Share of time at each effort level.
        var mix: [Double]
    }
    var name: String, symbol: String
}
#endif
