import Foundation

/// A workout that is going on right now, written down every few seconds. If the phone or watch closes the app, it comes back from this.
public struct KeptWorkout: Codable, Sendable, Equatable {
    public var activity: Activity, name: String?, symbol: String?
    public var start: Date
    /// When this was last written down.
    public var last: Date
    public var pausedFor: TimeInterval = 0, pausedAt: Date?
    public var km = 0.0, kcal = 0.0
    /// Heart rate every `step` seconds, pauses left out. Zero where there was none.
    public var heart: [Double] = []
    public var step: Double
    /// Belongs to the made-up person, not to the owner of the phone.
    public var example: Bool

    public init(activity: Activity, name: String? = nil, symbol: String? = nil, start: Date, step: Double = 5, example: Bool = false) {
        self.activity = activity; self.name = name; self.symbol = symbol; self.start = start; last = start; self.step = step; self.example = example
    }
    public func elapsed(_ now: Date) -> TimeInterval { max(0, (pausedAt ?? now).timeIntervalSince(start) - pausedFor) }

    /// The app is back and the workout never stopped. `counted` is the time Apple Health counted, which knows about pauses.
    public mutating func goOn(at now: Date, counted: TimeInterval? = nil, paused: Bool? = nil) {
        let gap = max(0, now.timeIntervalSince(last)), still = paused ?? (pausedAt != nil)
        if let c = counted, c > 0 {
            if still { pausedAt = min(now, start.addingTimeInterval(pausedFor + c)) } else { pausedAt = nil; pausedFor = max(0, now.timeIntervalSince(start) - c) }
        } else if still { pausedAt = pausedAt ?? last } else { pausedAt = nil }
        // No heart rate was heard while the app was closed. The hole keeps its place, so later beats stay at the right minute.
        let missed = min(Int(elapsed(now) / step) - heart.count, Int((gap / step).rounded(.up)))
        if missed > 0 { heart += Array(repeating: 0, count: missed) }
        last = now
    }
    /// What was recorded, up to the last time it was written down.
    public func workout(source: String) -> Workout {
        var w = Workout(activity: activity, start: start, minutes: max(0.1, elapsed(last) / 60), km: km > 0.02 ? km : nil, kcal: kcal > 1 ? kcal.rounded() : nil, step: step, heart: heart, source: source)
        w.end = max(w.end, pausedAt ?? last)
        return w
    }
}

/// Sets being written down, kept until they are saved or thrown away.
public struct KeptLifts: Codable, Sendable, Equatable {
    public var session: LiftSession, last: Date, example: Bool
    public init(session: LiftSession, last: Date, example: Bool) { self.session = session; self.last = last; self.example = example }
    /// Reopened much later, the session ended with its last change, not now.
    public func minutes(finished now: Date) -> Double { let end = now.timeIntervalSince(last) > 3600 ? last : now; return max(5, min(240, end.timeIntervalSince(session.start) / 60)) }
}
