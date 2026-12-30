import Foundation

public struct RecoveryPart: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable, CaseIterable { case variation, heart, sleep, load, breathing, temperature
        public var weight: Double { switch self { case .variation: 0.35; case .heart: 0.20; case .sleep: 0.25; case .load: 0.08; case .breathing: 0.07; case .temperature: 0.05 } }
    }
    public var kind: Kind
    /// Last night's value and the usual range, in the metric's own unit.
    public var value: Double, low: Double, high: Double
    /// Above 0 helps, below 0 holds back. In spreads from usual.
    public var push: Double
    /// Points this part added to or took from the score.
    public var points: Double
    public var id: String { kind.rawValue }
}

public struct Recovery: Sendable, Equatable {
    public var day: Day, score: Int
    public var usualLow: Int?, usualHigh: Int?
    public var parts: [RecoveryPart], missing: [RecoveryPart.Kind], sure: Sureness
    public enum Word: Sendable { case better, well, fair, low }
    /// Read against this person's own days, not a general scale.
    public var word: Word {
        guard let l = usualLow, let h = usualHigh else { return score >= 80 ? .better : score >= 62 ? .well : score >= 45 ? .fair : .low }
        if score > h + 2 { return .better }
        if score < l { return .low }
        return Double(score) >= Double(l) + 0.4 * Double(h - l) ? .well : .fair
    }
}

public enum RecoveryState: Sendable, Equatable {
    case ready(Recovery)
    case learning(nights: Int, need: Int)
    case onBreak(Break)
    /// A general recovery score doesn't fit, such as during pregnancy.
    case notSuited
    case noNight
    public var value: Recovery? { if case .ready(let r) = self { r } else { nil } }
}

public struct Baseline: Sendable {
    let data: Dataset, records: Records, cycle: CycleBook?
    public init(_ d: Dataset, _ r: Records, cycle: CycleBook? = nil) { data = d; records = r; self.cycle = cycle }

    func counts(_ d: Day) -> Bool {
        if let f = records.freshStart, d < f { return false }
        if let b = records.onBreak(d), b.reason == .ill || b.reason == .injured { return false }
        return true
    }
    /// Earlier days to compare with. When the cycle is followed and enough is known, only days from the same part of the cycle.
    public func days(before d: Day, window: Int = 60) -> [Day] {
        let all = PulseEngine.days(d - window, d - 1).filter(counts)
        guard let c = cycle, let half = c.half(d) else { return all }
        let same = PulseEngine.days(d - 120, d - 1).filter { counts($0) && c.half($0) == half }
        return same.count >= 20 ? same : all
    }
    public func usual(_ m: Metric, before d: Day, window: Int = 60, need: Int = Usual.need, log useLog: Bool = false) -> Usual? {
        let v = days(before: d, window: window).compactMap { data[m, $0] }.map { useLog ? Foundation.log(max($0, 1)) : $0 }
        return Usual(v, floor: useLog ? 0.08 : m.floor, need: need)
    }
}

public struct RecoveryModel: Sendable {
    let data: Dataset, base: Baseline, sleep: SleepBook, load: [Day: Double], records: Records
    public init(data: Dataset, records: Records, sleep: SleepBook, load: [Day: Double], cycle: CycleBook? = nil) {
        self.data = data; self.records = records; self.sleep = sleep; self.load = load; base = Baseline(data, records, cycle: cycle)
    }
    static func cap(_ x: Double, _ a: Double = -2.5, _ b: Double = 2.5) -> Double { min(b, max(a, x)) }

    /// Nights that can be compared with: a night and a heart signal.
    public func nights(before d: Day) -> Int { base.days(before: d).filter { sleep[$0] != nil && (data[.sleepingHeart, $0] ?? data[.restingHeart, $0]) != nil }.count }

    func raw(_ d: Day) -> (score: Double, parts: [RecoveryPart], missing: [RecoveryPart.Kind])? {
        guard let night = sleep[d] else { return nil }
        var parts: [RecoveryPart] = []
        func add(_ k: RecoveryPart.Kind, _ v: Double, _ lo: Double, _ hi: Double, _ push: Double) { parts.append(.init(kind: k, value: v, low: lo, high: hi, push: push, points: 0)) }
        // Heartbeat variation: one kind only, never a mix of the two.
        for m in [Metric.variationRMSSD, .variation] {
            if let v = data[m, d], let u = base.usual(m, before: d, log: true) { add(.variation, v, exp(u.low), exp(u.high), Self.cap(u.distance(log(max(v, 1))))); break }
        }
        for m in [Metric.sleepingHeart, .restingHeart] {
            if let v = data[m, d], let u = base.usual(m, before: d) { add(.heart, v, u.low, u.high, Self.cap(-u.distance(v))); break }
        }
        let need = sleep.need(records.profile, upTo: d - 1).minutes
        let s = sleep.recent(60, upTo: d - 1).map(\.asleepWithNaps), su = Usual(s, floor: 20)
        add(.sleep, night.asleepWithNaps, su?.low ?? need - 45, su?.high ?? need + 30, Self.cap((night.asleepWithNaps - need) / 45, -2.5, 1))
        let daily = days(d - 42, d - 1).map { load[$0] ?? 0 }
        if daily.contains(where: { $0 > 0 }), let b = Training.balance(daily), b.usual > 1 {
            add(.load, b.ratio, 0.75, 1.25, Self.cap(-(b.ratio - 1) / 0.4, -2, 0.5))
        }
        if let v = data[.breathing, d], let u = base.usual(.breathing, before: d) { add(.breathing, v, u.low, u.high, -max(0, Self.cap(u.distance(v)) - 0.5)) }
        if let v = data[.wristTemp, d], let u = base.usual(.wristTemp, before: d) { add(.temperature, v, u.low, u.high, -max(0, abs(Self.cap(u.distance(v))) - 1)) }
        let have = Set(parts.map(\.kind))
        guard have.contains(.variation) || have.contains(.heart) else { return nil }
        let w = parts.reduce(0) { $0 + $1.kind.weight }
        var z = 0.0
        for i in parts.indices { let p = parts[i].push * parts[i].kind.weight / w; z += p; parts[i].points = 15 * p }
        return (min(99, max(1, 72 + 15 * z)), parts, RecoveryPart.Kind.allCases.filter { !have.contains($0) })
    }

    public func score(_ d: Day) -> Double? { nights(before: d) >= Usual.need ? raw(d)?.score : nil }

    public func state(_ d: Day, history: [Day: Double]) -> RecoveryState {
        if let b = records.onBreak(d) { return .onBreak(b) }
        if records.follows(.pregnancy), let p = records.pregnancy, p.born == nil { return .notSuited }
        let n = nights(before: d)
        guard n >= Usual.need else { return .learning(nights: n + (sleep[d] == nil ? 0 : 1), need: Usual.need) }
        guard let r = raw(d) else { return .noNight }
        let past = days(d - 60, d - 1).compactMap { history[$0] }
        let u = past.count >= 14 ? (Int(Stats.quantile(past, 0.1).rounded()), Int(Stats.quantile(past, 0.9).rounded())) : nil
        let main: Set<RecoveryPart.Kind> = [.variation, .heart, .sleep]
        let sure: Sureness = n >= 40 && main.isDisjoint(with: r.missing) ? .very : main.intersection(r.missing).count <= 1 ? .fairly : .tooEarly
        return .ready(.init(day: d, score: Int(r.score.rounded()), usualLow: u?.0, usualHigh: u?.1, parts: r.parts, missing: r.missing, sure: sure))
    }
}
