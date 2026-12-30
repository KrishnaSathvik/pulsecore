import Foundation

/// Measures of how much the gaps between heartbeats vary. Shown only in Advanced data.
public struct Variation: Sendable, Equatable {
    public var count: Int, dropped: Int
    public var meanGap: Double, sdnn: Double, rmssd: Double, lnRmssd: Double, pnn50: Double, sd1: Double, sd2: Double, coefficient: Double

    /// Gaps in milliseconds. Impossible gaps (under 300, over 2000) and jumps over 20% are left out, together with the pairs they belong to.
    public init?(gaps: [Double], jump: Double = 0.2) {
        var good = gaps.map { $0 >= 300 && $0 <= 2000 }
        for i in gaps.indices where good[i] {
            let near = (max(0, i - 2)...min(gaps.count - 1, i + 2)).filter { $0 != i && gaps[$0] >= 300 && gaps[$0] <= 2000 }.map { gaps[$0] }
            if !near.isEmpty, abs(gaps[i] - Stats.median(near)) > jump * Stats.median(near) { good[i] = false }
        }
        let nn = gaps.indices.filter { good[$0] }.map { gaps[$0] }
        var d: [Double] = []
        for i in 1..<max(1, gaps.count) where good[i] && good[i - 1] { d.append(gaps[i] - gaps[i - 1]) }
        guard nn.count >= 20, d.count >= 15 else { return nil }
        count = nn.count; dropped = gaps.count - nn.count
        meanGap = Stats.mean(nn); sdnn = Stats.sd(nn)
        rmssd = (d.reduce(0) { $0 + $1 * $1 } / Double(d.count)).squareRoot()
        lnRmssd = log(max(rmssd, 0.001))
        pnn50 = 100 * Double(d.filter { abs($0) > 50 }.count) / Double(d.count)
        let v = Stats.sd(d) * Stats.sd(d)
        sd1 = (v / 2).squareRoot(); sd2 = max(0, 2 * sdnn * sdnn - v / 2).squareRoot()
        coefficient = 100 * sdnn / meanGap
    }
}
