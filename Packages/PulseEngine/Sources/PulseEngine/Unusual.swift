import Foundation

public enum Sign: String, Sendable, CaseIterable, Identifiable, Codable {
    case restingHeart, variation, breathing, wristTemp, oxygen
    public var id: String { rawValue }
    public var metric: Metric { switch self { case .restingHeart: .restingHeart; case .variation: .variation; case .breathing: .breathing; case .wristTemp: .wristTemp; case .oxygen: .oxygen } }
}
public struct SignReading: Sendable, Equatable, Identifiable {
    public var sign: Sign, value: Double, usual: Usual
    public var id: String { sign.rawValue }
    public var distance: Double { usual.distance(value) }
    public var inside: Bool { usual.contains(value) }
}
public struct Unusual: Sendable, Equatable {
    public var day: Day, signs: [SignReading], nights: Int
    public enum Kind: Sendable { case one, several, lasting }
    public var kind: Kind
}

public enum Signs {
    public static func readings(_ d: Day, _ data: Dataset, _ base: Baseline) -> [SignReading] {
        Sign.allCases.compactMap { s in
            guard let v = data[s.metric, d] ?? (s == .restingHeart ? data[.sleepingHeart, d] : nil),
                  let u = base.usual(data[s.metric, d] == nil ? .sleepingHeart : s.metric, before: d) else { return nil }
            return .init(sign: s, value: v, usual: u)
        }
    }
    /// Only clear changes: one sign very far out, two or more clearly out on the same night, or one outside for three nights running.
    public static func unusual(_ d: Day, _ data: Dataset, _ base: Baseline) -> Unusual? {
        let r = readings(d, data, base)
        var run: [Sign: Int] = [:]
        for x in r where !x.inside {
            var n = 1
            while n < 14, let y = readings(d - n, data, base).first(where: { $0.sign == x.sign }), !y.inside, (y.distance > 0) == (x.distance > 0) { n += 1 }
            run[x.sign] = n
        }
        let far = r.filter { abs($0.distance) >= 1.9 }, very = r.filter { abs($0.distance) >= 2.8 }, long = r.filter { (run[$0.sign] ?? 0) >= 3 && abs($0.distance) >= 1.5 }
        let nights = run.values.max() ?? 1
        if far.count >= 2 { return .init(day: d, signs: far.sorted { abs($0.distance) > abs($1.distance) }, nights: nights, kind: .several) }
        if !long.isEmpty { return .init(day: d, signs: long, nights: nights, kind: .lasting) }
        if !very.isEmpty { return .init(day: d, signs: very, nights: nights, kind: .one) }
        return nil
    }
}
