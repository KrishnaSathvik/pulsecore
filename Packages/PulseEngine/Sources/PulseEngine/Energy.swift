import Foundation

public struct EnergyPoint: Sendable, Equatable, Identifiable {
    /// Minutes after midnight. Past 1440 is after midnight.
    public var minute: Int, value: Double
    /// False for the hours still to come.
    public var past: Bool
    public var id: Int { minute }
}
public struct EnergyDay: Sendable, Equatable {
    public var day: Day, points: [EnergyPoint]
    /// Highest point, and the lowest point of the afternoon dip. The dip is only there if the line really rises again after it.
    public var best: EnergyPoint, dip: EnergyPoint?
    public var now: EnergyPoint?
}

/// PulseCore's own estimate. Sleep pressure and a daily rhythm (Borbely), plus last night's recovery and what was done.
public enum EnergyModel {
    static let build = 18.2, clear = 4.2

    /// Sleep pressure at a moment, from 0 (fresh) to 1, worked forward from four days earlier.
    static func pressure(at t: Date, sleep: [(Date, Date)]) -> Double {
        var s = 0.5, x = t.addingTimeInterval(-4 * 86_400)
        for (a, b) in sleep where b > x && a < t {
            let a1 = max(a, x), b1 = min(b, t)
            s = 1 - (1 - s) * exp(-a1.timeIntervalSince(x) / 3600 / build)
            s *= exp(-b1.timeIntervalSince(a1) / 3600 / clear)
            x = b1
        }
        return 1 - (1 - s) * exp(-t.timeIntervalSince(x) / 3600 / build)
    }

    public static func day(_ d: Day, now: Date?, sleep book: SleepBook, recovery: Double?, workouts: [Workout], load: [UUID: Double]) -> EnergyDay? {
        guard let n = book[d], let r = book.rhythm(upTo: d) ?? Optional(.init(asleep: book.asleepAt(n), up: book.upAt(n), asleepMoves: 0, upMoves: 0, nights: 1)) else { return nil }
        let cal = book.calendar, mid = (r.asleep + r.up) / 2 - 720 // minutes after midnight
        var spans: [(Date, Date)] = []
        for x in days(d - 4, d) {
            if let k = book[x] { for s in ([k.main] + k.naps) { spans.append((s.start, s.end)) } }
            else { let a = x.date(cal).addingTimeInterval((r.asleep - 720) * 60); spans.append((a, a.addingTimeInterval((r.up - r.asleep) * 60))) } // not recorded: assume the usual
        }
        spans.sort { $0.0 < $1.0 }
        let zero = d.date(cal), up = Int(n.main.end.timeIntervalSince(zero) / 60), bed = Int(r.asleep - 720) + 1440
        let from = max(0, (up + 14) / 15 * 15), to = max(from + 60, min(from + 20 * 60, (bed + 14) / 15 * 15))
        let done = workouts.filter { $0.start >= zero && $0.start < zero.addingTimeInterval(86_400) }
        var pts: [EnergyPoint] = []
        for m in stride(from: from, through: to, by: 15) {
            let t = zero.addingTimeInterval(Double(m) * 60)
            var e = 100 * (1.10 * (1 - pressure(at: t, sleep: spans)) - 0.07)
            let h = (Double(m) - mid) / 60 // hours since the middle of the night
            e -= 11 * cos(2 * .pi * (h - 10.8) / 12) // afternoon dip, about eleven hours after the middle of the night
            e -= 30 * exp(-Double(m - up) / 105) // slow start
            e -= 22 / (1 + exp(-(Double(m - bed) + 50) / 28)) // winding down
            if let r = recovery { e += 0.35 * (r - 72) }
            for w in done where w.end <= t { e -= min(22, 0.14 * (load[w.id] ?? 0)) * exp(-t.timeIntervalSince(w.end) / 3600 / 5) }
            pts.append(.init(minute: m, value: min(98, max(4, e)), past: now.map { t <= $0 } ?? true))
        }
        guard let best = pts.max(by: { $0.value < $1.value }) else { return nil }
        // The dip is a low point with a real rise after it, not the end of the day.
        var dip: EnergyPoint?
        for i in pts.indices.dropFirst().dropLast() where pts[i].minute > best.minute && pts[i].value <= pts[i - 1].value && pts[i].value < pts[i + 1].value {
            let after = pts[i...].map(\.value).max() ?? 0
            if after - pts[i].value >= 2 { dip = pts[i]; break }
        }
        let nowPoint = now.flatMap { x in pts.min { abs(zero.addingTimeInterval(Double($0.minute) * 60).timeIntervalSince(x)) < abs(zero.addingTimeInterval(Double($1.minute) * 60).timeIntervalSince(x)) } }
        return .init(day: d, points: pts, best: best, dip: dip, now: nowPoint)
    }
}

public enum StressState: Sendable, Equatable { case level(Double), moving, asleep, off }

/// PulseCore's own estimate: heart rate while sitting still, next to this person's own still hours. 0 to 10.
public struct StressModel: Sendable {
    let data: Dataset, sleep: SleepBook
    let still: Usual?
    public init(data: Dataset, sleep: SleepBook, upTo d: Day) {
        self.data = data; self.sleep = sleep
        var v: [Double] = [], seen = 0
        for x in days(d - 28, d) {
            let n = v.count
            for (i, s) in Self.sort(x, data, sleep).enumerated() where s == 1 { v.append(Double(data.heart[x]!.bins[i])) }
            if v.count - n >= 24 { seen += 1 }
        }
        still = seen >= 7 ? Usual(v, floor: 3, need: 7 * 24) : nil
    }
    /// For each 5 minutes: 0 off, 1 still, 2 moving, 3 asleep.
    static func sort(_ d: Day, _ data: Dataset, _ sleep: SleepBook) -> [Int] {
        guard let h = data.heart[d] else { return Array(repeating: 0, count: 288) }
        let zero = d.date(sleep.calendar)
        var out = h.bins.map { $0 > 0 ? 1 : 0 }
        func mark(_ a: Date, _ b: Date, _ v: Int) {
            let i = Int(floor(a.timeIntervalSince(zero) / 300)), j = Int(ceil(b.timeIntervalSince(zero) / 300))
            guard j > 0, i < 288 else { return }
            for k in max(0, i)..<max(max(0, i), min(288, j)) where out[k] != 0 { out[k] = v }
        }
        for i in 0..<288 where out[i] == 1 && (max(0, i - 2)...i).contains(where: { h.steps[$0] >= 40 }) { out[i] = 2 }
        for w in data.workouts where w.start < zero.addingTimeInterval(86_400) && w.end > zero.addingTimeInterval(-3600) { mark(w.start, w.end.addingTimeInterval(30 * 60), 2) }
        for x in [d, d + 1] { if let n = sleep[x] { for s in [n.main] + n.naps { mark(s.inBed ?? s.start, s.end, 3) } } }
        return out
    }
    public var ready: Bool { still != nil }
    public func day(_ d: Day) -> [StressState] {
        guard let u = still, let h = data.heart[d] else { return Array(repeating: .off, count: 288) }
        return Self.sort(d, data, sleep).enumerated().map { i, s in
            switch s { case 1: .level(min(10, max(0, 3.6 + 2 * u.distance(Double(h.bins[i]))))); case 2: .moving; case 3: .asleep; default: .off }
        }
    }
    /// Average for a day, or nil when there were under two still hours.
    public func average(_ d: Day) -> Double? {
        let v = day(d).compactMap { if case .level(let x) = $0 { x } else { nil } }
        return v.count >= 24 ? Stats.mean(v) : nil
    }
    public struct Cell: Sendable, Equatable, Identifiable { public var weekday: Int, block: Int, level: Double?; public var id: Int { weekday * 100 + block } }
    /// Typical level for each weekday and two-hour block from 6 AM to 10 PM, over four weeks.
    public func grid(upTo d: Day) -> [Cell] {
        var all: [Int: [Double]] = [:]
        for x in days(d - 27, d) {
            let v = day(x)
            for b in 0..<8 {
                let l = v[(72 + b * 24)..<(96 + b * 24)].compactMap { if case .level(let x) = $0 { x } else { nil } }
                if l.count >= 4 { all[x.weekday * 100 + b, default: []].append(Stats.mean(l)) }
            }
        }
        return (1...7).flatMap { w in (0..<8).map { b in .init(weekday: w, block: b, level: all[w * 100 + b].flatMap { $0.count >= 2 ? Stats.mean($0) : nil }) } }
    }
}
