import Foundation

/// One raw sleep record as Health has it.
public struct RawSleep: Sendable, Hashable {
    public enum Kind: Sendable { case inBed, awake, rem, light, deep, asleep }
    public var kind: Kind, start: Date, end: Date, source: String, zone: Int?
    public init(_ kind: Kind, _ start: Date, _ end: Date, source: String, zone: Int? = nil) { self.kind = kind; self.start = start; self.end = end; self.source = source; self.zone = zone }
}

public enum SleepBuilder {
    /// Turns raw records into sessions. Where two devices recorded the same night, the more detailed one is used, never a mix.
    public static func sessions(_ raw: [RawSleep], gap: TimeInterval = 90 * 60) -> [SleepSession] {
        let asleep = raw.filter { $0.kind != .inBed && $0.end > $0.start }
        let beds = raw.filter { $0.kind == .inBed }.sorted { $0.start < $1.start }
        var perSource: [SleepSession] = []
        for (source, items) in Dictionary(grouping: asleep, by: \.source) {
            var group: [RawSleep] = [], reach = Date.distantPast
            func close() {
                guard group.contains(where: { $0.kind != .awake }) else { group = []; return }
                var last = Date.distantPast, pieces: [SleepPiece] = []
                for r in group { // cut away any overlap inside one source
                    let s = max(r.start, last)
                    guard r.end > s else { continue }
                    let stage: SleepStage = switch r.kind { case .awake: .awake; case .rem: .rem; case .light: .light; case .deep: .deep; default: .asleep }
                    if let p = pieces.last, p.stage == stage, s.timeIntervalSince(p.end) < 1 { pieces[pieces.count - 1].end = r.end } else { pieces.append(.init(stage, s, r.end)) }
                    last = r.end
                }
                // Anything before the first sleep or after the last one is time in bed, not waking up at night.
                while pieces.first?.stage == .awake { pieces.removeFirst() }
                while pieces.last?.stage == .awake { pieces.removeLast() }
                perSource.append(.init(pieces: pieces, source: source, zone: group.first?.zone))
                group = []
            }
            for r in items.sorted(by: { $0.start < $1.start }) {
                if r.start.timeIntervalSince(reach) > gap { close() }
                group.append(r); reach = max(reach, r.end)
            }
            close()
        }
        // Keep the best source where sessions overlap.
        func worth(_ s: SleepSession) -> Double { s.asleep + (s.hasStages ? 100_000 : 0) }
        var kept: [SleepSession] = []
        for s in perSource.sorted(by: { worth($0) > worth($1) }) where !kept.contains(where: { $0.start < s.end && s.start < $0.end }) { kept.append(s) }
        return kept.sorted { $0.start < $1.start }.map { s in
            var s = s
            if let b = beds.first(where: { $0.start <= s.start && $0.end > s.start }) {
                // Join bed records that touch each other.
                s.inBed = beds.filter { $0.start <= s.start && $0.end >= b.start && s.start.timeIntervalSince($0.start) < 6 * 3600 }.map(\.start).min()
            }
            return s
        }
    }
}

public struct Night: Sendable, Equatable, Identifiable {
    /// The day the person woke up.
    public var day: Day
    public var main: SleepSession
    public var naps: [SleepSession]
    public var id: Day { day }
    public var asleep: Double { main.asleep }
    public var asleepWithNaps: Double { main.asleep + naps.reduce(0) { $0 + $1.asleep } }
}

/// All nights, with the times read off the clock where the person was.
public struct SleepBook: Sendable {
    public let nights: [Day: Night]
    public let calendar: Calendar

    public init(_ sessions: [SleepSession], _ calendar: Calendar) {
        self.calendar = calendar
        var g: [Day: [SleepSession]] = [:]
        for s in sessions where s.asleep >= 10 { g[Day(s.end, Self.cal(calendar, s.zone)), default: []].append(s) }
        nights = g.compactMapValues { list in
            guard let m = list.max(by: { $0.asleep < $1.asleep }) else { return nil }
            return m
        }.reduce(into: [:]) { r, e in r[e.key] = Night(day: e.key, main: e.value, naps: g[e.key]!.filter { $0 != e.value }) }
    }
    static func cal(_ c: Calendar, _ zone: Int?) -> Calendar {
        guard let z = zone, let t = TimeZone(secondsFromGMT: z) else { return c }
        var k = c; k.timeZone = t; return k
    }
    public subscript(_ d: Day) -> Night? { nights[d] }
    public func recent(_ n: Int, upTo d: Day) -> [Night] { days(d - (n - 1), d).compactMap { nights[$0] } }

    /// Minutes past noon of the day before, so evenings and early mornings line up. 11 PM is 660, 1 AM is 780.
    public func pastNoon(_ date: Date, _ s: SleepSession) -> Double { Double((Self.cal(calendar, s.zone).minuteOfDay(date) + 720) % 1440) }
    public func clock(_ date: Date, _ s: SleepSession) -> Int { Self.cal(calendar, s.zone).minuteOfDay(date) }
    public func asleepAt(_ n: Night) -> Double { pastNoon(n.main.start, n.main) }
    public func upAt(_ n: Night) -> Double { let a = asleepAt(n); return a + n.main.end.timeIntervalSince(n.main.start) / 60 }
    public func middle(_ n: Night) -> Double { (asleepAt(n) + upAt(n)) / 2 }

    /// Hours of sleep this person seems to need. Their own better nights, kept inside what is recommended for their age.
    public func need(_ p: Profile, upTo d: Day) -> (minutes: Double, own: Bool) {
        if let h = p.sleepNeed { return (h * 60, true) }
        let age = p.age(d) ?? 40
        let range: ClosedRange<Double> = age < 18 ? 480...600 : age >= 65 ? 420...480 : 420...540
        let x = recent(60, upTo: d).map(\.asleepWithNaps)
        guard x.count >= Usual.need else { return (age < 18 ? 540 : 465, false) }
        return (min(range.upperBound, max(range.lowerBound, Stats.quantile(x, 0.65))), true)
    }

    /// Minutes missed against need over the last two weeks. Nights without data are left out, and extra sleep counts back.
    public func short(_ need: Double, upTo d: Day, over n: Int = 14) -> (minutes: Double, nights: Int) {
        let x = recent(n, upTo: d)
        return (max(0, x.reduce(0) { $0 + need - $1.asleepWithNaps }), x.count)
    }

    /// Chance of being in the same state, asleep or awake, at the same time on two days in a row. 100 is the same every day.
    public func regularity(upTo d: Day, over n: Int = 28) -> Double? {
        let step = 5, per = 1440 / step
        var asleep: [Day: [Bool]] = [:]
        for x in days(d - n, d) {
            guard let night = nights[x] else { continue }
            for s in [night.main] + night.naps {
                for p in s.pieces where p.stage != .awake {
                    let c = Self.cal(calendar, s.zone)
                    var t = p.start
                    while t < p.end {
                        asleep[Day(t, c), default: Array(repeating: false, count: per)][c.minuteOfDay(t) / step] = true
                        t.addTimeInterval(Double(step) * 60)
                    }
                }
            }
        }
        // A day counts only if its night and the next one were both recorded. Otherwise missing looks like awake.
        let ok = days(d - n, d - 1).filter { nights[$0] != nil && nights[$0 + 1] != nil }
        var same = 0, all = 0
        for x in ok where ok.contains(x + 1) {
            guard let a = asleep[x], let b = asleep[x + 1] else { continue }
            for i in 0..<per { all += 1; if a[i] == b[i] { same += 1 } }
        }
        return all >= per * 7 ? -100 + 200 * Double(same) / Double(all) : nil
    }

    public struct Rhythm: Sendable, Equatable {
        /// Usual times, minutes past noon.
        public var asleep: Double, up: Double
        /// How much both move from night to night, minutes.
        public var asleepMoves: Double, upMoves: Double
        public var weekday: Double?, weekend: Double?
        /// How much later the middle of sleep is on days off, minutes.
        public var weekendShift: Double?
        /// Middle of sleep on days off, corrected for catching up. Minutes past noon.
        public var bodyClock: Double?
        public var nights: Int
    }
    public func rhythm(upTo d: Day, over n: Int = 28) -> Rhythm? {
        let x = recent(n, upTo: d)
        guard x.count >= 7 else { return nil }
        let work = x.filter { !$0.day.isWeekend }, free = x.filter { $0.day.isWeekend }
        var r = Rhythm(asleep: Stats.median(x.map(asleepAt)), up: Stats.median(x.map(upAt)), asleepMoves: Stats.mad(x.map(asleepAt)), upMoves: Stats.mad(x.map(upAt)), nights: x.count)
        if work.count >= 5, free.count >= 2 {
            let sw = Stats.mean(work.map(\.asleep)), sf = Stats.mean(free.map(\.asleep)), all = (sw * 5 + sf * 2) / 7
            let mw = Stats.mean(work.map(middle)), mf = Stats.mean(free.map(middle))
            r.weekday = sw; r.weekend = sf; r.weekendShift = mf - mw
            r.bodyClock = sf > all ? mf - (sf - all) / 2 : mf
        }
        return r
    }

    /// When to be asleep to get the sleep needed before waking at `wake` (minutes after midnight).
    public func tonight(need: Double, short: Double, wake: Int, d: Day) -> (asleep: Double, lightsOut: Double, toFallAsleep: Double) {
        let x = recent(28, upTo: d)
        let fall = x.compactMap(\.main.toFallAsleep), f = fall.count >= 5 ? Stats.median(fall) : 15
        let up = x.map(\.main.awake), a = up.count >= 5 ? Stats.median(up) : 20
        // Pay back a missed hour slowly: never more than 30 minutes a night.
        let extra = min(30, short / 7)
        let asleep = Double(wake) + 720 - need - a - extra
        return (asleep, asleep - f, f)
    }
}
