import Foundation

/// Repeatable random numbers, so the same data always gives the same answer.
public struct Seeded: RandomNumberGenerator, Sendable {
    var s: UInt64
    public init(_ seed: UInt64) { s = seed &+ 0x9E37_79B9_7F4A_7C15 }
    public mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    /// Bell-shaped, average 0, spread 1.
    public mutating func normal() -> Double {
        let u = max(unit(), 1e-12), v = unit()
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}

public enum Stats {
    public static func mean(_ x: [Double]) -> Double { x.isEmpty ? 0 : x.reduce(0, +) / Double(x.count) }
    public static func sd(_ x: [Double]) -> Double {
        guard x.count > 1 else { return 0 }
        let m = mean(x)
        return (x.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(x.count - 1)).squareRoot()
    }
    /// Straight-line interpolation between sorted values.
    public static func quantile(_ x: [Double], _ p: Double) -> Double {
        guard !x.isEmpty else { return 0 }
        let s = x.sorted(), k = Double(s.count - 1) * min(1, max(0, p)), i = Int(k)
        return i + 1 < s.count ? s[i] + (s[i + 1] - s[i]) * (k - Double(i)) : s[i]
    }
    public static func median(_ x: [Double]) -> Double { quantile(x, 0.5) }
    /// Median absolute deviation, scaled to match a standard deviation for bell-shaped data.
    public static func mad(_ x: [Double]) -> Double { let m = median(x); return 1.4826 * median(x.map { abs($0 - m) }) }

    /// Average on a clock, where 23:50 and 00:10 average to midnight. Minutes.
    public static func clockMean(_ minutes: [Double]) -> Double {
        let a = minutes.map { $0 / 1440 * 2 * .pi }
        let m = atan2(mean(a.map(sin)), mean(a.map(cos))) / (2 * .pi) * 1440
        let r = m < 0 ? m + 1440 : m
        return r >= 1440 - 1e-6 ? 0 : r
    }

    public static func correlation(_ x: [Double], _ y: [Double]) -> Double {
        guard x.count == y.count, x.count > 2 else { return 0 }
        let mx = mean(x), my = mean(y)
        var sxy = 0.0, sxx = 0.0, syy = 0.0
        for i in x.indices { let a = x[i] - mx, b = y[i] - my; sxy += a * b; sxx += a * a; syy += b * b }
        return sxx > 0 && syy > 0 ? sxy / (sxx * syy).squareRoot() : 0
    }
    public static func ranks(_ x: [Double]) -> [Double] {
        let order = x.indices.sorted { x[$0] < x[$1] }
        var r = Array(repeating: 0.0, count: x.count), i = 0
        while i < order.count {
            var j = i
            while j + 1 < order.count, x[order[j + 1]] == x[order[i]] { j += 1 }
            for k in i...j { r[order[k]] = Double(i + j) / 2 + 1 }
            i = j + 1
        }
        return r
    }
    public static func rankCorrelation(_ x: [Double], _ y: [Double]) -> Double { correlation(ranks(x), ranks(y)) }

    /// Middle of all pairwise slopes. One odd day barely moves it.
    public static func slope(_ x: [Double], _ y: [Double]) -> Double {
        guard x.count == y.count, x.count > 1 else { return 0 }
        var s: [Double] = []
        for i in 0..<x.count - 1 { for j in i + 1..<x.count where x[j] != x[i] { s.append((y[j] - y[i]) / (x[j] - x[i])) } }
        return median(s)
    }

    /// Middle of all differences between two groups (Hodges and Lehmann).
    public static func shift(_ a: [Double], _ b: [Double]) -> Double {
        median(a.flatMap { x in b.map { x - $0 } })
    }

    /// How often chance alone gives a difference in averages at least this big, by shuffling who is in which group.
    public static func chance(_ a: [Double], _ b: [Double], rounds: Int = 2000, seed: UInt64 = 7) -> Double {
        guard a.count > 1, b.count > 1 else { return 1 }
        let real = abs(mean(a) - mean(b)), total = a.reduce(0, +) + b.reduce(0, +)
        var pool = a + b, r = Seeded(seed), hits = 0
        let n = a.count, m = b.count
        for _ in 0..<rounds {
            var sum = 0.0
            for i in 0..<n { let j = i + Int(r.next() % UInt64(pool.count - i)); pool.swapAt(i, j); sum += pool[i] }
            if abs(sum / Double(n) - (total - sum) / Double(m)) >= real - 1e-12 { hits += 1 }
        }
        return Double(hits + 1) / Double(rounds + 1)
    }

    /// Range the difference most likely falls in, by drawing the days again many times.
    public static func likelyRange(_ a: [Double], _ b: [Double], level: Double = 0.9, rounds: Int = 1000, seed: UInt64 = 11) -> ClosedRange<Double> {
        guard a.count > 1, b.count > 1 else { return 0...0 }
        var r = Seeded(seed), out: [Double] = []
        for _ in 0..<rounds {
            let x = (0..<a.count).map { _ in a[Int(r.next() % UInt64(a.count))] }, y = (0..<b.count).map { _ in b[Int(r.next() % UInt64(b.count))] }
            out.append(mean(x) - mean(y))
        }
        let lo = quantile(out, (1 - level) / 2), hi = quantile(out, 1 - (1 - level) / 2)
        return min(lo, hi)...max(lo, hi)
    }

    /// Benjamini and Hochberg: the more pairs are looked at, the stronger each has to be.
    public static func corrected(_ p: [Double]) -> [Double] {
        let n = p.count, order = p.indices.sorted { p[$0] < p[$1] }
        var q = Array(repeating: 1.0, count: n), least = 1.0
        for k in stride(from: n - 1, through: 0, by: -1) { least = min(least, p[order[k]] * Double(n) / Double(k + 1)); q[order[k]] = least }
        return q
    }

    /// Moving average that weighs recent days more. Weight 2 / (N + 1).
    public static func movingAverage(_ x: [Double], days n: Int) -> [Double] {
        guard let f = x.first else { return [] }
        let l = 2 / (Double(n) + 1)
        var e = f
        return x.enumerated().map { i, v in if i > 0 { e = l * v + (1 - l) * e }; return e }
    }
}
