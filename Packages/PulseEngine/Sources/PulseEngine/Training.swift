import Foundation

public enum Effort: Int, CaseIterable, Sendable, Codable { case easy, steady, hard, veryHard
    public var name: String { ["Easy", "Steady", "Hard", "Very hard"][rawValue] }
}

public struct HeartLimits: Sendable, Equatable {
    public var rest: Double, top: Double
    public var measured: Bool
    public static let edges = [0.6, 0.75, 0.9]
    public init(rest: Double, top: Double, measured: Bool = false) { self.rest = rest; self.top = max(top, rest + 40); self.measured = measured }
    /// Highest heart rate from age (208 - 0.7 x age), or what was really seen if that is higher.
    public init(profile: Profile, rest: Double?, seen: Double?, today: Day) {
        let guess = profile.age(today).map { 208 - 0.7 * Double($0) } ?? 180
        let top = profile.topHeart ?? max(guess, seen ?? 0)
        self.init(rest: rest ?? 62, top: top, measured: profile.topHeart != nil || (seen ?? 0) > guess)
    }
    public init(_ d: Dataset, _ p: Profile, _ today: Day) {
        let rest = d.series(.restingHeart, today - 60, today).map(\.value)
        // One odd spike should not set the top: take the third highest workout.
        let tops = d.workouts.compactMap(\.topHeart).sorted(by: >)
        self.init(profile: p, rest: rest.isEmpty ? nil : Stats.median(rest), seen: tops.count >= 3 ? tops[2] : nil, today: today)
    }
    public func share(_ bpm: Double) -> Double { min(1.05, max(0, (bpm - rest) / (top - rest))) }
    public func effort(_ bpm: Double) -> Effort { let s = share(bpm); return s < 0.6 ? .easy : s < 0.75 ? .steady : s < 0.9 ? .hard : .veryHard }
    /// Heart rate where each level starts.
    public func starts(_ e: Effort) -> Double { e == .easy ? rest : rest + Self.edges[e.rawValue - 1] * (top - rest) }
}

public enum Training {
    /// Minutes at each effort level. Heart rate decides wherever there is any, so the minutes and the colored bars always tell the same story.
    public static func effort(_ w: Workout, _ h: HeartLimits) -> [Double]? {
        let g = w.heart.filter { $0 > 0 }
        guard g.count >= 3 else {
            if let e = w.effort, e.count == 4 { return e }
            guard let f = w.felt else { return nil }
            let k = f <= 3 ? 0 : f <= 6 ? 1 : f <= 8 ? 2 : 3
            return (0..<4).map { $0 == k ? w.minutes : 0 }
        }
        var out = [0.0, 0, 0, 0]
        for b in g { out[h.effort(b).rawValue] += w.minutes / Double(g.count) }
        return out
    }
    public struct Bar: Sendable, Equatable { public var bpm: Double, effort: Effort }
    /// The same heart rate as at most about 110 bars. Height is the average. Color is a level that was really there, picked so the colors add up to the minutes.
    /// Nil where there was no heart rate.
    public static func bars(_ heart: [Double], _ h: HeartLimits, about: Int = 56) -> [Bar?] {
        let k = max(1, heart.count / about)
        var owed = [0.0, 0, 0, 0], part = 0.0
        return stride(from: 0, to: heart.count, by: k).map { i in
            let s = heart[i..<min(heart.count, i + k)].filter { $0 > 0 }
            guard !s.isEmpty else { return nil }
            var here = [0.0, 0, 0, 0]
            for b in s { here[h.effort(b).rawValue] += 1 }
            for e in 0..<4 { owed[e] += here[e] }
            part = Double(s.count)
            let e = (0..<4).filter { here[$0] > 0 }.max { owed[$0] < owed[$1] }!
            owed[e] -= part
            return Bar(bpm: Stats.mean(s), effort: Effort(rawValue: e)!)
        }
    }
    /// Training impulse: time, weighted by how high the heart rate was. Nil without heart rate.
    public static func impulse(_ w: Workout, _ h: HeartLimits, _ sex: Sex) -> Double? {
        let g = w.heart.filter { $0 > 0 }
        guard g.count >= 3 else { return nil }
        let per = w.minutes / Double(g.count)
        return g.reduce(0) { t, b in
            let x = h.share(b), m = 0.64 * exp(1.92 * x), f = 0.86 * exp(1.67 * x)
            return t + per * x * (sex == .male ? m : sex == .female ? f : (m + f) / 2)
        }
    }
    /// Load for every workout. Those without heart rate use time and how hard it felt, scaled to this person's other workouts.
    public static func load(_ all: [Workout], _ h: HeartLimits, _ sex: Sex) -> [UUID: Double] {
        var out: [UUID: Double] = [:], ratios: [Double] = []
        for w in all { if let i = impulse(w, h, sex) { out[w.id] = i; if let f = w.felt { ratios.append(i / max(1, w.minutes * Double(f))) } } }
        let k = ratios.count >= 3 ? Stats.median(ratios) : 0.3
        for w in all where out[w.id] == nil { out[w.id] = w.minutes * Double(w.felt ?? 4) * k }
        return out
    }
    public struct Balance: Sendable, Equatable { public var recent: Double, usual: Double; public var ratio: Double { usual > 0 ? recent / usual : 1 }
        public enum Word: Sendable { case lighter, same, more, muchMore }
        public var word: Word { ratio < 0.75 ? .lighter : ratio <= 1.25 ? .same : ratio <= 1.6 ? .more : .muchMore }
    }
    public static func balance(_ daily: [Double]) -> Balance? {
        guard daily.count >= 28 else { return nil }
        return .init(recent: Stats.movingAverage(daily, days: 7).last!, usual: Stats.movingAverage(daily, days: 28).last!)
    }
    /// Foster's monotony: weekly average over spread. Advanced data only.
    public static func monotony(_ week: [Double]) -> Double? { let s = Stats.sd(week); return week.count == 7 && s > 0 ? Stats.mean(week) / s : nil }

    /// How much the heart sped up from the first half to the second at the same pace, percent. Needs 20 steady minutes.
    public static func drift(_ w: Workout) -> Double? {
        let i = w.heart.indices.filter { w.heart[$0] > 0 && w.pace.indices.contains($0) && w.pace[$0] > 0 }
        guard w.minutes >= 20, i.count >= 10 else { return nil }
        let half = i.count / 2
        func beatsPerKm(_ s: ArraySlice<Int>) -> Double { Stats.mean(s.map { w.heart[$0] * w.pace[$0] }) }
        let a = beatsPerKm(i[..<half]), b = beatsPerKm(i[half...])
        return a > 0 ? 100 * (b - a) / a : nil
    }
    public struct Split: Sendable, Equatable, Identifiable { public var n: Int, minutes: Double, heart: Double?, part: Double; public var id: Int { n } }
    /// Time for each kilometer or mile.
    public static func splits(_ w: Workout, unitKm: Double) -> [Split] {
        guard !w.pace.isEmpty, w.step > 0 else { return [] }
        var out: [Split] = [], dist = 0.0, time = 0.0, hr: [Double] = []
        for (i, p) in w.pace.enumerated() {
            var left = w.step / 60
            if i < w.heart.count, w.heart[i] > 0 { hr.append(w.heart[i]) }
            guard p > 0 else { continue }
            while left > 1e-9 {
                let need = (unitKm - dist) * p, use = min(left, need)
                time += use; dist += use / p; left -= use
                if dist >= unitKm - 1e-9 { out.append(.init(n: out.count + 1, minutes: time, heart: hr.isEmpty ? nil : Stats.mean(hr), part: 1)); dist = 0; time = 0; hr = [] }
            }
        }
        if dist > 0.1 * unitKm { out.append(.init(n: out.count + 1, minutes: time / dist * unitKm, heart: hr.isEmpty ? nil : Stats.mean(hr), part: dist / unitKm)) }
        return out
    }
}

public enum Strength {
    /// Estimated heaviest single lift. Only for 1 to 10 reps, where the estimate holds up.
    public static func best(_ kg: Double, _ reps: Int) -> Double? { reps == 1 ? kg : (2...10).contains(reps) && kg > 0 ? kg * (1 + Double(reps) / 30) : nil }
    public static func best(_ e: LiftEntry) -> Double? { e.sets.filter(\.done).compactMap { best($0.kg, $0.reps) }.max() }
    public static func volume(_ e: LiftEntry) -> Double { e.sets.filter(\.done).reduce(0) { $0 + $1.kg * Double($1.reps) } }
    public static func volume(_ s: LiftSession) -> Double { s.entries.reduce(0) { $0 + volume($1) } }

    public struct Point: Sendable, Equatable, Identifiable { public var at: Date, best: Double?, top: LiftSet, volume: Double; public var id: Date { at } }
    public static func history(_ exercise: String, _ all: [LiftSession]) -> [Point] {
        all.sorted { $0.start < $1.start }.compactMap { s in
            let e = s.entries.filter { $0.exercise == exercise }, sets = e.flatMap(\.sets).filter(\.done)
            guard let top = sets.max(by: { ($0.kg, $0.reps) < ($1.kg, $1.reps) }) else { return nil }
            return .init(at: s.start, best: e.compactMap(best).max(), top: top, volume: e.reduce(0) { $0 + volume($1) })
        }
    }
    /// Working sets for each muscle group.
    public static func sets(_ all: [LiftSession], _ find: (String) -> Exercise?) -> [Muscle: Int] {
        var o: [Muscle: Int] = [:]
        for e in all.flatMap(\.entries) { if let m = find(e.exercise)?.muscle { o[m, default: 0] += e.sets.filter(\.done).count } }
        return o
    }
}

public enum BodyMath {
    /// Energy used at rest in a day, kcal.
    public static func resting(kg: Double, cm: Double, age: Int, sex: Sex) -> Double {
        let b = 10 * kg + 6.25 * cm - 5 * Double(age)
        return sex == .male ? b + 5 : sex == .female ? b - 161 : b - 78
    }
    public static func bmi(kg: Double, cm: Double) -> Double { kg / (cm / 100 * cm / 100) }
    /// Average of up to seven days ending on each day, so daily water changes don't matter. Needs three values.
    public static func smooth(_ x: [(day: Day, value: Double)], days n: Int = 7) -> [(day: Day, value: Double)] {
        x.compactMap { p in
            let w = x.filter { $0.day <= p.day && $0.day > p.day - n }.map(\.value)
            return w.count >= 3 ? (p.day, Stats.mean(w)) : nil
        }
    }
}
