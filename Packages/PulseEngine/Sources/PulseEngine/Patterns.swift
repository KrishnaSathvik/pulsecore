import Foundation

public extension Outcome {
    /// Whether less is what most people want. Only used for wording and order, never to judge.
    var lessIsBetter: Bool { [.fallAsleep, .awake, .sleepingHeart, .stressSeen].contains(self) }
    /// A difference smaller than this is not worth telling anyone.
    var worth: Double { switch self { case .fallAsleep: 4; case .sleepLength: 12; case .awake: 5; case .deep: 6; case .sleepingHeart: 1.2; case .variation: 3; case .recovery: 4; case .energyFelt, .moodFelt: 0.35; case .stressSeen: 0.5 } }
}

public struct PairedDay: Sendable, Equatable, Identifiable { public var day: Day, yes: Bool, amount: Double?, value: Double; public var id: Day { day } }

public struct Pattern: Sendable, Equatable, Identifiable {
    public var habit: String, outcome: Outcome
    public var days: [PairedDay]
    public var withMiddle: Double, withoutMiddle: Double, difference: Double
    public var likely: ClosedRange<Double>
    public var chance: Double, corrected: Double, sure: Sureness
    /// Another habit that often happened on the same days, which could be the real reason.
    public var alsoCommon: String?
    /// True when weekdays and weekends point the same way, false when they don't, nil when there is too little to tell.
    public var holdsAllWeek: Bool?
    public var id: String { habit + "|" + outcome.rawValue }
    public var withDays: [Double] { days.filter(\.yes).map(\.value) }
    public var withoutDays: [Double] { days.filter { !$0.yes }.map(\.value) }
}

public struct PatternFinder: Sendable {
    let data: Dataset, records: Records, sleep: SleepBook, recovery: [Day: Double], stress: [Day: Double]
    public init(data: Dataset, records: Records, sleep: SleepBook, recovery: [Day: Double], stress: [Day: Double]) { self.data = data; self.records = records; self.sleep = sleep; self.recovery = recovery; self.stress = stress }

    /// Yes, no, or nil for "nobody knows". Nil is never treated as no.
    public func did(_ h: Habit, _ d: Day) -> (yes: Bool, amount: Double?)? {
        if let a = records.checkIns[d]?.habits[h.id] { return (a == .yes, amount(h, d)) }
        switch h.from {
        case .walked(let m)?: return amount(h, d).map { ($0 >= m, $0) }
        case .atLeast(let k, let v)?: return data.days[d] == nil ? nil : ((data[k, d] ?? 0) >= v, data[k, d])
        case .workoutAfter(let m)?:
            guard data.days[d] != nil else { return nil }
            return (data.workouts.contains { Day($0.start, sleep.calendar) == d && sleep.calendar.minuteOfDay($0.start) >= m }, nil)
        case nil: return nil
        }
    }
    func amount(_ h: Habit, _ d: Day) -> Double? {
        guard case .walked = h.from else { return nil }
        guard data.days[d] != nil else { return nil }
        // Brisk minutes from recorded walks, or from steps at about 100 a minute.
        let w = data.workouts.filter { ($0.activity == .walk || $0.activity == .hike) && Day($0.start, sleep.calendar) == d }.reduce(0) { $0 + $1.minutes }
        guard let h = data.heart[d] else { return w > 0 ? w : nil }
        let zero = d.date(sleep.calendar), other = data.workouts.filter { ![.walk, .hike].contains($0.activity) && $0.start < zero.addingTimeInterval(86_400) && $0.end > zero }
        let brisk = h.steps.indices.filter { i in
            let t = zero.addingTimeInterval(Double(i) * 300 + 150)
            return h.steps[i] >= 300 && !other.contains { t >= $0.start && t < $0.end }
        }
        return max(w, Double(brisk.count) * 5)
    }
    /// What followed that day. Sleep and recovery are read from the next morning.
    public func value(_ o: Outcome, after d: Day) -> Double? {
        switch o {
        case .fallAsleep: sleep[d + 1]?.main.toFallAsleep
        case .sleepLength: sleep[d + 1]?.asleep
        case .awake: sleep[d + 1]?.main.awake
        case .deep: sleep[d + 1].flatMap { $0.main.hasStages ? $0.main.minutes(.deep) : nil }
        case .sleepingHeart: data[.sleepingHeart, d + 1]
        case .variation: data[.variation, d + 1]
        case .recovery: recovery[d + 1]
        case .energyFelt: records.checkIns[d + 1]?.energy.map(Double.init)
        case .moodFelt: records.checkIns[d + 1]?.mood.map(Double.init)
        case .stressSeen: stress[d]
        }
    }
    public func pairs(_ h: Habit, _ o: Outcome, _ a: Day, _ b: Day) -> [PairedDay] {
        days(a, b).compactMap { d in
            guard records.onBreak(d) == nil, let x = did(h, d), let v = value(o, after: d) else { return nil }
            return .init(day: d, yes: x.yes, amount: x.amount, value: v)
        }
    }
    /// Takes out what the day of the week explains, so a habit that only happens on busy Thursdays doesn't get the blame for Thursday.
    static func evened(_ p: [PairedDay]) -> [PairedDay] {
        let all = Stats.mean(p.map(\.value)), pull = 4.0
        let shift = Dictionary(grouping: p, by: \.day.weekday).mapValues { g in g.reduce(0) { $0 + $1.value - all } / (Double(g.count) + pull) }
        return p.map { var x = $0; x.value -= shift[x.day.weekday] ?? 0; return x }
    }
    static func chance(_ p: [PairedDay]) -> Double {
        let e = evened(p), a = e.filter(\.yes).map(\.value), b = e.filter { !$0.yes }.map(\.value)
        let first = Stats.chance(a, b)
        return first < 0.005 ? Stats.chance(a, b, rounds: 10_000, seed: 21) : first // look closer at the strong ones
    }
    static func judge(_ a: [Double], _ b: [Double], q: Double, worth: Double) -> Sureness {
        let m = min(a.count, b.count)
        guard m >= 10, q <= 0.1, abs(Stats.mean(a) - Stats.mean(b)) >= worth else { return .tooEarly }
        return m >= 20 && q <= 0.004 ? .very : .fairly
    }
    /// All pairs worth showing, strongest first, over the last 90 days.
    public func all(upTo d: Day, over n: Int = 90) -> [Pattern] {
        let end = d - 1, habits = records.habits.filter { $0.on || $0.from != nil }
        var out: [Pattern] = []
        for h in habits {
            for o in Outcome.allCases {
                let p = pairs(h, o, d - n, end), a = p.filter(\.yes).map(\.value), b = p.filter { !$0.yes }.map(\.value)
                guard a.count >= 5, b.count >= 5 else { continue }
                out.append(.init(habit: h.id, outcome: o, days: p, withMiddle: Stats.median(a), withoutMiddle: Stats.median(b), difference: Stats.shift(a, b), likely: Stats.likelyRange(a, b),
                                 chance: Self.chance(p), corrected: 1, sure: .tooEarly, alsoCommon: nil, holdsAllWeek: Self.week(p)))
            }
        }
        let q = Stats.corrected(out.map(\.chance))
        for i in out.indices {
            out[i].corrected = q[i]
            out[i].sure = Self.judge(out[i].withDays, out[i].withoutDays, q: q[i], worth: out[i].outcome.worth)
            if out[i].holdsAllWeek == false, out[i].sure == .very { out[i].sure = .fairly }
            out[i].alsoCommon = together(out[i], habits)
        }
        return out.sorted { ($0.sure.rawValue, -$0.corrected, abs($0.difference) / $0.outcome.worth) > ($1.sure.rawValue, -$1.corrected, abs($1.difference) / $1.outcome.worth) }
    }
    static func week(_ p: [PairedDay]) -> Bool? {
        func d(_ x: [PairedDay]) -> Double? { let a = x.filter(\.yes).map(\.value), b = x.filter { !$0.yes }.map(\.value); return a.count >= 4 && b.count >= 4 ? Stats.mean(a) - Stats.mean(b) : nil }
        guard let a = d(p.filter { !$0.day.isWeekend }), let b = d(p.filter { $0.day.isWeekend }) else { return nil }
        return a * b > 0
    }
    /// The other habit whose yes days line up most, in either direction.
    func together(_ p: Pattern, _ habits: [Habit]) -> String? {
        var best: (String, Double)?
        for h in habits where h.id != p.habit {
            var a: [Double] = [], b: [Double] = []
            for x in p.days { if let y = did(h, x.day) { a.append(x.yes ? 1 : 0); b.append(y.yes ? 1 : 0) } }
            guard a.count >= 20 else { continue }
            let c = abs(Stats.correlation(a, b))
            if c >= 0.25, c > (best?.1 ?? 0) { best = (h.id, c) }
        }
        return best?.0
    }
}

public struct TrialResult: Sendable, Equatable {
    public enum Verdict: Sendable { case changed, noDifference, cantTell }
    public var verdict: Verdict, with: [Double], without: [Double], difference: Double, likely: ClosedRange<Double>, chance: Double
    public var kept: Int, planned: Int
}
public enum TrialMaker {
    /// Half do and half don't days, shuffled, with never more than three of the same in a row.
    public static func plan(days n: Int, seed: UInt64) -> [Bool] {
        var r = Seeded(seed)
        for _ in 0..<500 {
            let p = (0..<n).map { $0 < n / 2 }.shuffled(using: &r)
            var run = 1, ok = true
            for i in 1..<n { run = p[i] == p[i - 1] ? run + 1 : 1; if run > 3 { ok = false; break } }
            if ok { return p }
        }
        return (0..<n).map { $0 % 2 == 0 }
    }
    public static func result(_ t: Trial, _ f: PatternFinder) -> TrialResult {
        var a: [Double] = [], b: [Double] = [], kept = 0
        for (i, plan) in t.plan.enumerated() {
            guard let did = t.did[t.start + i] else { continue }
            if did == plan { kept += 1 }
            // Only days that went to plan are compared. The rest are shown as such.
            if did == plan, let v = f.value(t.outcome, after: t.start + i) { if plan { a.append(v) } else { b.append(v) } }
        }
        let c = Stats.chance(a, b), d = a.isEmpty || b.isEmpty ? 0 : Stats.mean(a) - Stats.mean(b), l = Stats.likelyRange(a, b)
        let verdict: TrialResult.Verdict = min(a.count, b.count) < 5 ? .cantTell : c <= 0.05 && abs(d) >= t.outcome.worth ? .changed : max(abs(l.lowerBound), abs(l.upperBound)) < 2.5 * t.outcome.worth ? .noDifference : .cantTell
        return .init(verdict: verdict, with: a, without: b, difference: d, likely: l, chance: c, kept: kept, planned: t.plan.count)
    }
}
