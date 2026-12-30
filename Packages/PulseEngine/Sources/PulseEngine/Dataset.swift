import Foundation

public enum SleepStage: Int, Codable, Sendable, CaseIterable { case awake, rem, light, deep, asleep /* no detail */ }

public struct SleepPiece: Codable, Hashable, Sendable {
    public var stage: SleepStage, start: Date, end: Date
    public init(_ stage: SleepStage, _ start: Date, _ end: Date) { self.stage = stage; self.start = start; self.end = end }
    public var minutes: Double { end.timeIntervalSince(start) / 60 }
}

/// One stretch of sleep: a night, a nap, or a day sleep after a night shift.
public struct SleepSession: Codable, Hashable, Sendable, Identifiable {
    public var pieces: [SleepPiece]
    /// When the person got into bed, if a phone or watch recorded it.
    public var inBed: Date?
    public var source: String
    /// Seconds from UTC where the person slept, if known.
    public var zone: Int?
    public init(pieces: [SleepPiece], inBed: Date? = nil, source: String = "", zone: Int? = nil) {
        self.pieces = pieces.sorted { $0.start < $1.start }; self.inBed = inBed; self.source = source; self.zone = zone
    }
    public var id: Date { start }
    public var start: Date { pieces.first { $0.stage != .awake }?.start ?? pieces.first?.start ?? .distantPast }
    public var end: Date { pieces.last { $0.stage != .awake }?.end ?? pieces.last?.end ?? .distantPast }
    public func minutes(_ s: SleepStage) -> Double {
        pieces.filter { $0.stage == s && $0.end > start && $0.start < end }.reduce(0) { $0 + $1.minutes }
    }
    public var asleep: Double { pieces.filter { $0.stage != .awake }.reduce(0) { $0 + $1.minutes } }
    public var awake: Double { minutes(.awake) }
    public var hasStages: Bool { pieces.contains { $0.stage == .deep || $0.stage == .rem } }
    /// Minutes from getting into bed to falling asleep. Nil when nobody recorded getting into bed.
    public var toFallAsleep: Double? {
        guard let b = inBed, b < start else { return nil }
        let m = start.timeIntervalSince(b) / 60
        return m <= 240 ? m : nil
    }
    public var middle: Date { start.addingTimeInterval(end.timeIntervalSince(start) / 2) }
}

public enum Activity: String, Codable, Sendable, CaseIterable {
    case walk, run, hike, cycle, swim, strength, functional, intervals, yoga, pilates, row, stairs, dance, boxing, sport, elliptical, wheelchair, other
}

public struct Workout: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID, activity: Activity, start: Date, end: Date
    public var minutes: Double, km: Double?, kcal: Double?, climb: Double?
    /// Seconds between points in `heart`, `pace` and `along`.
    public var step: Double
    public var heart: [Double]
    /// Minutes per kilometer at each point. Zero where unknown.
    public var pace: [Double]
    /// Minutes at each effort level, for a workout without heart rate. With heart rate they are worked out from it.
    public var effort: [Double]?
    /// How hard it felt, 1 to 10.
    public var felt: Int?
    public var cadence: Double?, power: Double?, stride: Double?, contact: Double?, bounce: Double?
    public var source: String, name: String?
    public init(id: UUID = UUID(), activity: Activity, start: Date, minutes: Double, km: Double? = nil, kcal: Double? = nil, climb: Double? = nil,
                step: Double = 60, heart: [Double] = [], pace: [Double] = [], effort: [Double]? = nil, felt: Int? = nil, source: String = "", name: String? = nil) {
        self.id = id; self.activity = activity; self.start = start; self.end = start.addingTimeInterval(minutes * 60); self.minutes = minutes
        self.km = km; self.kcal = kcal; self.climb = climb; self.step = step; self.heart = heart; self.pace = pace; self.effort = effort
        self.felt = felt; self.source = source; self.name = name
    }
    public var averageHeart: Double? { let h = heart.filter { $0 > 0 }; return h.isEmpty ? nil : h.reduce(0, +) / Double(h.count) }
    public var topHeart: Double? { heart.max().flatMap { $0 > 0 ? $0 : nil } }
}

/// Heart rate through one day. Zero means the watch was off or took no reading.
public struct DayHeart: Codable, Hashable, Sendable {
    /// Average for each 5 minutes, 288 values.
    public var bins: [UInt8]
    /// Lowest and highest for each hour, 24 values.
    public var low: [UInt8], high: [UInt8]
    /// Steps in each 5 minutes, 288 values.
    public var steps: [UInt16]
    public init(bins: [UInt8] = Array(repeating: 0, count: 288), low: [UInt8] = Array(repeating: 0, count: 24), high: [UInt8] = Array(repeating: 0, count: 24),
                steps: [UInt16] = Array(repeating: 0, count: 288)) { self.bins = bins; self.low = low; self.high = high; self.steps = steps }
    /// Share of the day with a reading.
    public var coverage: Double { Double(bins.filter { $0 > 0 }.count) / 288 }
}

public struct HeartRecording: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID, at: Date, average: Double?
    /// The words Apple used, such as "sinus rhythm".
    public var result: String
    /// Millivolts at `rate` samples a second. Kept short: the first 10 seconds.
    public var wave: [Float], rate: Double
    public init(id: UUID = UUID(), at: Date, average: Double?, result: String, wave: [Float], rate: Double) {
        self.id = id; self.at = at; self.average = average; self.result = result; self.wave = wave; self.rate = rate
    }
}

public struct Pressure: Codable, Hashable, Sendable, Identifiable {
    public var at: Date, upper: Double, lower: Double, pulse: Double?, source: String
    public init(at: Date, upper: Double, lower: Double, pulse: Double? = nil, source: String = "") { self.at = at; self.upper = upper; self.lower = lower; self.pulse = pulse; self.source = source }
    public var id: Date { at }
    public var gap: Double { upper - lower }
}

/// Gaps between heartbeats from one short recording. Used only in Advanced data.
public struct BeatSeries: Codable, Hashable, Sendable, Identifiable {
    public var at: Date, gaps: [Double] /* ms */, source: String
    public init(at: Date, gaps: [Double], source: String = "") { self.at = at; self.gaps = gaps; self.source = source }
    public var id: Date { at }
}

public struct SourceInfo: Codable, Hashable, Sendable, Identifiable {
    public var name: String, device: String?, kinds: Set<String>, first: Day, last: Day, count: Int
    public init(name: String, device: String?, kinds: Set<String>, first: Day, last: Day, count: Int) { self.name = name; self.device = device; self.kinds = kinds; self.first = first; self.last = last; self.count = count }
    public var id: String { name + (device ?? "") }
}

public enum Flow: Int, Codable, Sendable, CaseIterable { case none, light, medium, heavy, some, spotting }

/// Everything read from Apple Health, boiled down. It can always be thrown away and read again.
public struct Dataset: Codable, Sendable, Equatable {
    public var days: [Day: [Metric: Double]] = [:]
    public var sleep: [SleepSession] = []
    public var workouts: [Workout] = []
    public var heart: [Day: DayHeart] = [:]
    public var recordings: [HeartRecording] = []
    public var pressure: [Pressure] = []
    public var beats: [BeatSeries] = []
    public var flow: [Day: Flow] = [:]
    public var sources: [SourceInfo] = []
    public var readAt: Date?
    public init() {}

    public var isEmpty: Bool { days.isEmpty && sleep.isEmpty && workouts.isEmpty && heart.isEmpty }
    public subscript(_ m: Metric, _ d: Day) -> Double? { days[d]?[m] }
    public mutating func set(_ m: Metric, _ d: Day, _ v: Double?) { days[d, default: [:]][m] = v }
    public var firstDay: Day? { days.keys.min() }
    public var lastDay: Day? { days.keys.max() }

    /// Values for a metric between two days, oldest first. Days without a value are left out.
    public func series(_ m: Metric, _ a: Day, _ b: Day) -> [(day: Day, value: Double)] {
        PulseEngine.days(a, b).compactMap { d in days[d]?[m].map { (d, $0) } }
    }
    public func latest(_ m: Metric, upTo d: Day) -> (day: Day, value: Double)? {
        days.filter { $0.key <= d && $0.value[m] != nil }.max { $0.key < $1.key }.map { ($0.key, $0.value[m]!) }
    }
}
