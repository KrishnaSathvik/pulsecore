import Foundation

public enum Span: String, Sendable, CaseIterable, Identifiable { case week, month, year
    public var id: String { rawValue }
    public func range(_ today: Day) -> (now: ClosedRange<Int>, before: ClosedRange<Int>) {
        let n = self == .week ? 7 : self == .month ? 30 : 365
        return ((today.n - n)...(today.n - 1), (today.n - 2 * n)...(today.n - n - 1))
    }
}
public struct Change: Sendable, Equatable, Identifiable {
    public enum Topic: String, Sendable, CaseIterable { case sleep, bedtime, restingHeart, recovery, active, strength, steps, fitness, weight, mood }
    public var topic: Topic, now: Double, before: Double?, series: [Double?]
    /// Big enough next to normal ups and downs to be worth saying.
    public var clear: Bool
    public var id: String { topic.rawValue }
    public var difference: Double { before.map { now - $0 } ?? 0 }
}

public extension Analysis {
    func value(_ t: Change.Topic, _ d: Day) -> Double? {
        switch t {
        case .sleep: sleep[d]?.asleep
        case .bedtime: sleep[d].map { sleep.asleepAt($0) }
        case .restingHeart: data[.restingHeart, d]
        case .recovery: recoveryHistory[d]
        case .active: data.days[d] == nil && sleep[d] == nil ? nil : activeMinutes(d)
        case .strength: data.days[d] == nil && sleep[d] == nil ? nil : (workouts(on: d).contains { $0.activity == .strength } ? 1 : 0)
        case .steps: data[.steps, d]
        case .fitness: data[.fitness, d]
        case .weight: data[.weight, d]
        case .mood: records.checkIns[d]?.mood.map(Double.init)
        }
    }
    func lookBack(_ s: Span) -> [Change] {
        let r = s.range(today), cut = s == .week ? 1 : s == .month ? 3 : 30
        return Change.Topic.allCases.compactMap { t in
            if t == .weight && !records.follows(.weight) { return nil }
            let a = r.now.compactMap { value(t, Day($0)) }, b = r.before.compactMap { value(t, Day($0)) }
            let need = t == .fitness || t == .weight ? 1 : s == .week ? 3 : 8
            guard a.count >= need else { return nil }
            let sum = t == .active || t == .strength, weeks = Double(r.now.count) / 7
            let now = sum ? a.reduce(0, +) / weeks : Stats.mean(a), before = b.count >= max(need, s == .year ? 120 : s == .month && need > 1 ? 12 : need) ? (sum ? b.reduce(0, +) / weeks : Stats.mean(b)) : nil
            let series: [Double?] = stride(from: r.now.lowerBound, through: r.now.upperBound, by: cut).map { i in
                let v = (i..<min(i + cut, r.now.upperBound + 1)).compactMap { value(t, Day($0)) }
                return v.isEmpty ? nil : sum && cut > 1 ? v.reduce(0, +) / Double(v.count) * 7 : Stats.mean(v)
            }
            let noise = max(Stats.sd(a), Stats.sd(b)), n = Double(min(a.count, max(1, b.count)))
            let worth: Double = switch t { case .sleep, .bedtime: 10; case .restingHeart: 1; case .recovery: 3; case .active: 20; case .strength: 0.5; case .steps: 500; case .fitness: 0.5; case .weight: 0.5; case .mood: 0.3 }
            let gap = before.map { abs(now - $0) } ?? 0
            return Change(topic: t, now: now, before: before, series: series, clear: gap >= worth && (sum || gap > 1.6 * noise * (2 / n).squareRoot()))
        }
    }
    /// The one line at the top of a look back.
    func lookBackTitle(_ c: [Change], _ s: Span) -> String {
        let clear = c.filter { $0.clear && $0.topic != .bedtime }.sorted { rank($0) > rank($1) }
        guard let f = clear.first else {
            // With only a few nights, "steady" would speak of sleep and heart that nobody has compared yet.
            if (1..<Usual.need).contains(nightsSoFar) { return "Too early to compare your sleep and heart" }
            if !c.contains(where: { $0.before != nil }) { return "Too early to see what changed" }
            return "A steady \(s.rawValue). Most things stayed at your usual."
        }
        return words.changeTitle(f, s)
    }
    private func rank(_ c: Change) -> Double { abs(c.difference) / max(1e-6, abs(c.before ?? 1)) * (c.topic == .active ? 0.4 : c.topic == .strength ? 0.1 : c.topic == .steps ? 0.7 : 1.6) }
}
public extension Words {
    func topicName(_ t: Change.Topic) -> String { switch t { case .sleep: "Sleep"; case .bedtime: "Fell asleep at"; case .restingHeart: "Resting heart rate"; case .recovery: "Recovery"; case .active: "Active time a week"; case .strength: "Strength days a week"; case .steps: "Steps a day"; case .fitness: "Fitness"; case .weight: "Weight"; case .mood: "Mood" } }
    func topicValue(_ t: Change.Topic, _ v: Double) -> String {
        switch t { case .sleep, .active: hm(v); case .bedtime: pastNoon(v); case .restingHeart: number(v) + " bpm"; case .recovery: number(v); case .strength: number(v, 1); case .steps: number((v / 100).rounded() * 100); case .fitness: number(v, 1); case .weight: weight(v); case .mood: number(v, 1) + " of 5" }
    }
    func changeTitle(_ c: Change, _ s: Span) -> String {
        let up = c.difference > 0, p = "than the \(s.rawValue) before"
        return switch c.topic {
        case .sleep: "You slept \(hm(abs(c.difference))) \(up ? "more" : "less") a night \(p)."
        case .bedtime: "You fell asleep \(up ? "later" : "earlier") \(p)."
        case .restingHeart: "Your resting heart rate was \(up ? "higher" : "lower") \(p)."
        case .recovery: "You recovered \(up ? "better" : "less") \(p)."
        case .active: "You moved \(up ? "more" : "less") \(p)."
        case .strength: "You did strength training \(up ? "more" : "less") often \(p)."
        case .steps: "You walked \(up ? "more" : "less") \(p)."
        case .fitness: "Your fitness went \(up ? "up" : "down") a little."
        case .weight: "Your weight went \(up ? "up" : "down") by \(weight(abs(c.difference)))."
        case .mood: "Your mood was \(up ? "better" : "lower") \(p)."
        }
    }
    func changeNote(_ c: Change, _ s: Span) -> String {
        guard let b = c.before else { return "Nothing earlier to compare with yet" }
        if topicValue(c.topic, c.now) == topicValue(c.topic, b) { return "The same as before" }
        if !c.clear { return "\(topicValue(c.topic, b)) before, about the same" }
        return "\(c.topic == .bedtime ? (c.difference > 0 ? "Later" : "Earlier") : c.difference > 0 ? "Up" : "Down") from \(topicValue(c.topic, b))"
    }
}
