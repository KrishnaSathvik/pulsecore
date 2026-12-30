import Foundation

/// What Apple Health can answer for this person. The first day and Today are built around it.
public enum HealthHas: Sendable, Equatable {
    /// Enough nights for everything.
    case ready
    /// A watch worn at night, but fewer nights than recovery needs.
    case nights(Int)
    /// A watch, and no night with it yet.
    case newWatch
    /// Only what an iPhone records by itself.
    case phone
    /// Health was not shared, or it is empty.
    case nothing
}

/// Everything worked out from one read of the data. Made once, then only looked at.
public struct Analysis: Sendable {
    public let data: Dataset, records: Records, calendar: Calendar, now: Date, today: Day, words: Words
    public let sleep: SleepBook, cycle: CycleBook, limits: HeartLimits, baseline: Baseline
    public let load: [UUID: Double], dailyLoad: [Day: Double]
    public let recoveryHistory: [Day: Double]
    public let stress: StressModel, stressHistory: [Day: Double]
    let model: RecoveryModel

    public init(data raw: Dataset, records: Records, calendar: Calendar, now: Date, use24: Bool = false) {
        let today = Day(now, calendar), data = Self.merge(raw, records, calendar)
        self.data = data; self.records = records; self.calendar = calendar; self.now = now; self.today = today
        words = Words(metric: records.settings.metric, calendar: calendar, use24: use24)
        sleep = SleepBook(data.sleep, calendar)
        cycle = CycleBook(health: data.flow, own: records.cycle)
        limits = HeartLimits(data, records.profile, today)
        load = Training.load(data.workouts, limits, records.profile.sex)
        var daily: [Day: Double] = [:]
        for w in data.workouts { daily[Day(w.start, calendar), default: 0] += load[w.id] ?? 0 }
        dailyLoad = daily
        let c = records.follows(.cycle) ? cycle : nil
        baseline = Baseline(data, records, cycle: c)
        let model = RecoveryModel(data: data, records: records, sleep: sleep, load: daily, cycle: c)
        self.model = model
        var h: [Day: Double] = [:]
        for d in days(max(data.firstDay ?? today, today - 400), today) { if let s = model.score(d) { h[d] = s } }
        recoveryHistory = h
        let stress = StressModel(data: data, sleep: sleep, upTo: today - 1)
        self.stress = stress
        var sh: [Day: Double] = [:]
        if stress.ready { for d in data.heart.keys { if let a = stress.average(d) { sh[d] = a } } }
        stressHistory = sh
    }

    /// Adds what was typed in by hand to what Health has.
    static func merge(_ d: Dataset, _ r: Records, _ cal: Calendar) -> Dataset {
        var d = d
        let summed: Set<Metric> = [.water, .caffeine, .alcohol, .energyIn, .protein, .carbs, .fat, .fiber, .sugar, .sodium, .mindful]
        for e in r.entries.sorted(by: { $0.at < $1.at }) {
            let k = Day(e.at, cal)
            d.set(e.metric, k, summed.contains(e.metric) ? (d[e.metric, k] ?? 0) + e.value : e.value)
        }
        // A workout made here is also in Health once it was saved there. It must count once.
        let known = Set(d.workouts.map(\.id))
        var w = d.workouts + r.addedWorkouts.filter { !known.contains($0.id) }
        for l in r.lifts where !w.contains(where: { $0.start < l.start.addingTimeInterval(l.minutes * 60) && l.start < $0.end && ($0.activity == .strength || $0.activity == .functional) }) {
            w.append(Workout(id: l.id, activity: .strength, start: l.start, minutes: l.minutes, felt: l.felt, source: "PulseCore", name: l.name))
        }
        for i in w.indices { if let f = r.workoutFelt[w[i].id] { w[i].felt = f } }
        d.workouts = w.sorted { $0.start < $1.start }
        d.pressure = (d.pressure + r.pressure).sorted { $0.at < $1.at }
        return d
    }

    public func recovery(_ d: Day) -> RecoveryState { model.state(d, history: recoveryHistory) }
    /// How much this person can see today. `nothingFromHealth` is asked separately, because typed-in notes are part of `data` here.
    public func has(nothingFromHealth: Bool, watchPaired: Bool) -> HealthHas {
        let n = nightsSoFar
        if n >= Usual.need { return .ready }
        if n > 0 { return .nights(n) }
        if nothingFromHealth { return .nothing }
        let lately = data.latest(.restingHeart, upTo: today).map { today - $0.day < 30 } ?? false, now = data.heart[today]?.high.contains { $0 > 0 } ?? false
        return watchPaired || lately || now ? .newWatch : .phone
    }
    /// Nights that count toward recovery so far, last night included.
    public var nightsSoFar: Int { model.nights(before: today) + (sleep[today] != nil && (data[.sleepingHeart, today] ?? data[.restingHeart, today]) != nil ? 1 : 0) }
    public func signs(_ d: Day) -> [SignReading] { Signs.readings(d, data, baseline) }
    public func unusual(_ d: Day) -> Unusual? { records.onBreak(d) == nil ? Signs.unusual(d, data, baseline) : nil }
    public func energy(_ d: Day) -> EnergyDay? { EnergyModel.day(d, now: d == today ? now : nil, sleep: sleep, recovery: recoveryHistory[d], workouts: data.workouts, load: load) }
    public var need: (minutes: Double, own: Bool) { sleep.need(records.profile, upTo: today) }
    public var finder: PatternFinder { PatternFinder(data: data, records: records, sleep: sleep, recovery: recoveryHistory, stress: stressHistory) }
    public func patterns() -> [Pattern] { finder.all(upTo: today) }
    public func habit(_ id: String) -> Habit? { records.habits.first { $0.id == id } }

    public func usualSleep(before d: Day) -> Usual? { Usual(sleep.recent(60, upTo: d - 1).map(\.asleep), floor: 15) }
    public func usualStage(_ s: SleepStage, before d: Day) -> Usual? { Usual(sleep.recent(60, upTo: d - 1).filter(\.main.hasStages).map { $0.main.minutes(s) }, floor: s == .awake ? 5 : 8) }

    public func workouts(on d: Day) -> [Workout] { data.workouts.filter { Day($0.start, calendar) == d } }
    public func workouts(from a: Day, to b: Day) -> [Workout] { data.workouts.filter { let d = Day($0.start, calendar); return d >= a && d <= b } }
    public func effort(_ w: Workout) -> [Double]? { Training.effort(w, limits) }
    public func activeMinutes(_ d: Day) -> Double { workouts(on: d).reduce(0) { $0 + $1.minutes } }
    public func effort(on d: Day) -> [Double] {
        workouts(on: d).reduce([0, 0, 0, 0]) { t, w in let e = effort(w) ?? [w.minutes, 0, 0, 0]; return (0..<4).map { t[$0] + e[$0] } }
    }
    public var loadBalance: Training.Balance? {
        guard let first = data.workouts.first.map({ Day($0.start, calendar) }), today - first >= 28 else { return nil }
        return Training.balance(days(today - 42, today).map { dailyLoad[$0] ?? 0 })
    }

    public struct RingMark: Sendable, Equatable, Identifiable { public enum Kind: Sendable { case asleep, moving, resting, off }
        public var minute: Int, kind: Kind, heart: Double; public var id: Int { minute }
        public init(minute: Int, kind: Kind, heart: Double) { self.minute = minute; self.kind = kind; self.heart = heart } }
    /// The last 24 hours in 10-minute marks, for the ring on Today.
    public var ring: [RingMark] {
        let first = now.addingTimeInterval(-86_400 + 60)
        return (0..<144).map { i in
            let t = first.addingTimeInterval(Double(i) * 600), d = Day(t, calendar), m = calendar.minuteOfDay(t), b = m / 5
            let h = data.heart[d], v = [b, min(287, b + 1)].compactMap { k in h.map { Double($0.bins[k]) } }.filter { $0 > 0 }
            let hr = v.isEmpty ? 0 : Stats.mean(v)
            let asleep = [d, d + 1].contains { k in sleep[k].map { n in ([n.main] + n.naps).contains { t >= $0.start && t < $0.end } } ?? false }
            let moving = data.workouts.contains { t.addingTimeInterval(300) >= $0.start && t.addingTimeInterval(300) < $0.end } || (h.map { Int($0.steps[b]) + Int($0.steps[min(287, b + 1)]) >= 600 } ?? false)
            return .init(minute: m, kind: asleep ? .asleep : moving ? .moving : hr > 0 ? .resting : .off, heart: hr)
        }
    }

    // Goals: this week so far, never a streak.
    public func done(_ g: Goal, on d: Day) -> Bool {
        switch g.kind {
        case .sleepHours(let h): (sleep[d]?.asleepWithNaps ?? 0) >= h * 60 - 5
        case .sameBedtime: sleep[d].flatMap { n in sleep.rhythm(upTo: d - 1).map { abs(sleep.asleepAt(n) - $0.asleep) <= 30 } } ?? false
        case .activeMinutes: activeMinutes(d) > 0
        case .strengthDays: workouts(on: d).contains { $0.activity == .strength || $0.activity == .functional }
        case .stepsDays(let s): (data[.steps, d] ?? 0) >= s
        case .water(let ml): (data[.water, d] ?? 0) >= ml
        case .habit(let id): habit(id).flatMap { finder.did($0, d)?.yes } ?? false
        case .custom(let s): records.checkIns[d]?.habits["goal:" + s] == .yes
        }
    }
    public func progress(_ g: Goal, week d: Day) -> (done: Double, of: Double) {
        let w = days(d.weekStart, min(today, d.weekStart + 6))
        if case .activeMinutes(let m) = g.kind { return (w.reduce(0) { $0 + activeMinutes($1) }, m) }
        return (Double(w.filter { done(g, on: $0) }.count), Double(g.perWeek))
    }
}
