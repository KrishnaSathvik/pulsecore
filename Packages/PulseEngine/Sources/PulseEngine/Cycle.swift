import Foundation

public struct CycleBook: Sendable {
    public struct Period: Sendable, Equatable, Identifiable { public var start: Day, end: Day; public var id: Day { start }; public var length: Int { end - start + 1 } }
    public let flow: [Day: Flow]
    public let periods: [Period]
    /// From one period start to the next. Gaps over 90 days are breaks in tracking, not cycles.
    public let lengths: [(start: Day, days: Int)]
    public let hormonal: Bool

    public init(health: [Day: Flow], own: CycleInfo) {
        let f = health.merging(own.flow) { _, mine in mine }
        flow = f; hormonal = own.hormonalBirthControl
        let bleeding = f.filter { $0.value != .none && $0.value != .spotting }.keys.sorted()
        var p: [Period] = []
        for d in bleeding { if let l = p.last, d - l.end <= 2 { p[p.count - 1].end = d } else { p.append(.init(start: d, end: d)) } }
        periods = p
        lengths = zip(p, p.dropFirst()).map { ($0.start, $1.start - $0.start) }.filter { $0.1 >= 15 && $0.1 <= 90 }
    }
    public var recentLengths: [Double] { lengths.suffix(6).map { Double($0.days) } }
    public var usualLength: Double? { recentLengths.count >= 2 ? Stats.median(recentLengths) : nil }
    public var usualPeriod: Double? { let l = periods.dropLast().suffix(6).map { Double($0.length) }; return l.count >= 2 ? Stats.median(l) : nil }
    /// Longest minus shortest of the last six.
    public var varies: Int? { let r = recentLengths; return r.count >= 3 ? Int(r.max()! - r.min()!) : nil }

    /// Day 1 is the first day of a period. Nil if the last period was too long ago to count from.
    public func dayOfCycle(_ d: Day) -> Int? {
        guard let p = periods.last(where: { $0.start <= d }) else { return nil }
        let n = d - p.start + 1
        return n <= 90 ? n : nil
    }
    public struct Next: Sendable, Equatable { public var from: Day, likely: Day, to: Day, sure: Sureness }
    public func next(after d: Day) -> Next? {
        guard let p = periods.last(where: { $0.start <= d }), let l = usualLength, d - p.start < Int(l) + 45 else { return nil }
        let s = max(1, (Stats.mad(recentLengths) * 1.2816).rounded(.up)), n = recentLengths.count
        return .init(from: p.start + Int(l - s), likely: p.start + Int(l.rounded()), to: p.start + Int((l + s).rounded()), sure: n >= 6 && s <= 3 ? .very : n >= 3 && s <= 6 ? .fairly : .tooEarly)
    }
    public enum Phase: Int, Sendable, CaseIterable { case period, before, middle, after }
    /// An estimate from the calendar alone. Not used with hormonal birth control, where these parts don't apply.
    public func phase(_ d: Day) -> Phase? {
        guard !hormonal, let p = periods.last(where: { $0.start <= d }) else { return nil }
        if d <= p.end { return .period }
        let length: Double
        if let known = lengths.first(where: { $0.start == p.start }) { length = Double(known.days) } else if let u = usualLength { length = u } else { return nil }
        let n = Double(d - p.start + 1)
        guard n <= length + 7 else { return nil }
        let release = length - 12.4 // Bull et al. 2019
        return n < release - 2 ? .before : n <= release + 1 ? .middle : .after
    }
    /// First or second half, used to compare like with like.
    public func half(_ d: Day) -> Int? { phase(d).map { $0 == .after ? 2 : 1 } }

    public struct PhaseAverage: Sendable, Equatable, Identifiable { public var phase: Phase, value: Double, count: Int; public var id: Int { phase.rawValue } }
    public func averages(_ value: (Day) -> Double?, upTo d: Day, over n: Int = 180) -> [PhaseAverage] {
        var g: [Phase: [Double]] = [:]
        for x in days(d - n, d) { if let p = phase(x), let v = value(x) { g[p, default: []].append(v) } }
        return Phase.allCases.compactMap { p in g[p].flatMap { $0.count >= 5 ? .init(phase: p, value: Stats.mean($0), count: $0.count) : nil } }
    }
}

public extension Pregnancy {
    /// Weeks and days along, counted back from the due date (40 weeks).
    func along(_ d: Day) -> (weeks: Int, days: Int)? { let n = 280 - (due - d); return n >= 0 && n <= 301 && born == nil ? (n / 7, n % 7) : nil }
    func since(_ d: Day) -> Int? { born.map { d - $0 } }
}
