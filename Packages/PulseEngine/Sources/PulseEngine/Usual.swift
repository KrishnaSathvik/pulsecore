import Foundation

/// What is normal for this person: the middle 80% of their own recent days.
public struct Usual: Codable, Sendable, Equatable {
    public var low: Double, middle: Double, high: Double, spread: Double, count: Int
    public static let need = 14
    /// 1.2816 spreads each side of the middle holds 80% of bell-shaped data.
    public init?(_ values: [Double], floor: Double = 0, need: Int = Usual.need) {
        guard values.count >= need else { return nil }
        middle = Stats.median(values)
        spread = max(Stats.mad(values), floor, 1e-9)
        low = middle - 1.2816 * spread; high = middle + 1.2816 * spread; count = values.count
    }
    /// How many spreads away from the middle.
    public func distance(_ v: Double) -> Double { (v - middle) / spread }
    public func contains(_ v: Double) -> Bool { v >= low && v <= high }
    /// Where a value sits between low (0) and high (1). Can go outside.
    public func position(_ v: Double) -> Double { high > low ? (v - low) / (high - low) : 0.5 }
    public enum Place: Sendable { case below, lowEnd, inside, highEnd, above }
    public func place(_ v: Double) -> Place {
        if v < low { return .below }; if v > high { return .above }
        let p = position(v)
        return p < 0.25 ? .lowEnd : p > 0.75 ? .highEnd : .inside
    }
}

public enum Sureness: Int, Codable, Sendable, Comparable, CaseIterable {
    case tooEarly, fairly, very
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    public var words: String { ["Too early to say", "Fairly sure", "Very sure"][rawValue] }
}

public extension Metric {
    /// The smallest spread worth calling a spread. Stops very steady people from being told every beat is unusual.
    var floor: Double {
        switch self {
        case .restingHeart, .sleepingHeart: 1.5
        case .walkingHeart: 3
        case .variation, .variationRMSSD: 4
        case .breathing: 0.4
        case .oxygen: 0.7
        case .wristTemp: 0.12
        case .steps: 500
        case .fitness: 0.5
        case .weight: 0.3
        case .noise: 2
        default: 0
        }
    }
}
