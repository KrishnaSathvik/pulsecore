import Foundation

/// A made-up person, for "See an example" and for the screenshots. Nothing here comes from anyone real.
public enum Example {
    public enum Kind: String, Sendable, CaseIterable { case everyday, unusual, newcomer, pregnant, afterBirth, menopause }

    static let lastNight: [(SleepStage, Double)] = [(.light, 18), (.deep, 26), (.light, 34), (.rem, 12), (.light, 41), (.awake, 4), (.light, 17), (.deep, 22), (.light, 30), (.rem, 24), (.light, 36), (.awake, 11), (.light, 22), (.deep, 10), (.light, 27), (.rem, 29), (.light, 25), (.awake, 6), (.light, 15), (.rem, 36), (.awake, 3), (.light, 8)]

    /// One night on its own, for the first screen.
    public static let oneNight: SleepSession = {
        var at = Date(timeIntervalSince1970: 0)
        return .init(pieces: lastNight.map { s, m in let a = at; at = a.addingTimeInterval(m * 60); return .init(s, a, at) })
    }()

    static func night(_ asleep: Double, _ r: inout Seeded, wakeful: Double = 1) -> [(SleepStage, Double)] {
        var out: [(SleepStage, Double)] = [], left = asleep, c = 0
        while left > 8 {
            let deep = max(0, [27.0, 20, 10, 3, 0, 0][min(c, 5)] * (0.75 + 0.5 * r.unit())), rem = [10.0, 21, 28, 33, 34, 30][min(c, 5)] * (0.75 + 0.5 * r.unit())
            for (s, m) in [(SleepStage.light, 15 + 12 * r.unit()), (.deep, deep), (.light, 22 + 22 * r.unit()), (.rem, rem)] where m >= 3 && left > 0 {
                let k = min(m, left); out.append((s, k.rounded())); left -= k
            }
            if left > 20, r.unit() < 0.8 { out.append((.awake, (3 + 7 * r.unit()) * wakeful)) }
            c += 1
        }
        return out
    }

    /// Moves a heart rate just enough for `effort` minutes at each level, one point a minute. The highest points stay the highest.
    static func fit(_ h: [Double], _ effort: [Double], _ l: HeartLimits) -> [Double] {
        var out = h, at = 0; let order = h.indices.sorted { (h[$0], $0) < (h[$1], $1) }
        for e in Effort.allCases {
            let n = e == .veryHard ? h.count - at : min(h.count - at, Int(effort[e.rawValue])), group = order[at..<at + n]; at += n
            guard let f = group.first, let g = group.last else { continue }
            // Two beats away from the next level, so rounding can't tip a minute over.
            let low = (e == .easy ? 0 : l.starts(e)) + 2, high = (e == .veryHard ? 220 : l.starts(Effort(rawValue: e.rawValue + 1)!)) - 2
            var a = min(high, max(low, h[f])), b = min(high, max(low, h[g]))
            if b - a < 5, h[g] > h[f] { if h[f] < low { b = min(high, a + 5) } else if h[g] > high { a = max(low, b - 5) } }
            for i in group { out[i] = (h[g] > h[f] ? a + (b - a) * (h[i] - h[f]) / (h[g] - h[f]) : a).rounded() }
        }
        return out
    }

    public static func make(now: Date, calendar cal: Calendar, kind: Kind = .everyday) -> (Dataset, Records) {
        var d = Dataset(), rec = Records(), r = Seeded(2026)
        let today = Day(now, cal), first = today - (kind == .newcomer ? 5 : 410)
        rec.profile.birthYear = today.year - (kind == .menopause ? 51 : 35); rec.profile.sex = .female; rec.profile.height = 168; rec.profile.wakeAt = 6 * 60 + 45
        let watch = "Apple Watch", weekNights: [Double: (Double, Double, Double)] = [6: (694, 401, 31), 5: (708, 425, 16), 4: (726, 472, 28), 3: (712, 458, 21), 2: (700, 382, 41), 1: (680, 414, 23)]
        func at(_ day: Day, _ minute: Double) -> Date { day.date(cal).addingTimeInterval(minute * 60) }

        // Cycle first, because temperature follows it.
        var starts: [Day] = [], s = today - 9
        while s >= first - 40 { starts.append(s); s = s - (28 + Int((r.unit() * 4).rounded())) }
        starts.reverse()
        if kind == .everyday || kind == .unusual { for p in starts where p >= first { for (i, f) in [Flow.medium, .heavy, .medium, .light, .spotting].enumerated() where p + i <= today { d.flow[p + i] = f } } }
        func late(_ x: Day) -> Bool { guard let p = starts.last(where: { $0 <= x }) else { return false }; let n = starts.first { $0 > x } ?? p + 29; return n - x <= 13 }

        let coffeeTest = TrialMaker.plan(days: 14, seed: 5), lightTest = TrialMaker.plan(days: 14, seed: 9)
        var walked: [Day: Double] = [:], yes: [Day: Set<String>] = [:]
        for x in days(first, today) {
            let wd = x.weekday, w = x == today - 1 ? 50 : max(0, (Int(x.n) % 3 == 0 ? 2 + 22 * r.unit() : 14 + 60 * r.unit()))
            walked[x] = w.rounded()
            var h: Set<String> = []
            if r.unit() < (w >= 30 ? 0.22 : 0.52) { h.insert("coffeeLate") }
            if r.unit() < (wd == 5 || wd == 6 ? 0.55 : 0.12) { h.insert("alcohol") }
            if r.unit() < (wd >= 5 ? 0.4 : 0.22) { h.insert("mealLate") }
            if r.unit() < 0.5 { h.insert("screens") }
            if r.unit() < 0.55 { h.insert("sunlight") }
            if let i = Self.index(x, today - 34) { if coffeeTest[i] { h.insert("coffeeLate") } else { h.remove("coffeeLate") } }
            if let i = Self.index(x, today - 5) { if lightTest[i] != (i == 3) { h.insert("sunlight") } else { h.remove("sunlight") } }
            yes[x] = h
        }

        // Nights
        for x in days(first + 1, today) {
            let ago = Double(today - x), y = yes[x - 1]!, w = walked[x - 1]!
            let end: [(SleepStage, Double)]
            var start = 706 + (x.isWeekend ? 34 : 0) + 17 * r.normal() + (y.contains("alcohol") ? 12 : 0), asleep = 424 + (x.isWeekend ? 34 : 0) + 24 * r.normal() - (y.contains("alcohol") ? 14 : 0) - ago * 0.03
            if kind != .everyday && kind != .unusual && kind != .newcomer { asleep -= 30 }
            if x == today && kind != .afterBirth && kind != .menopause { start = 672; end = lastNight }
            else if let q = weekNights[ago], kind != .afterBirth, kind != .menopause {
                start = q.0; var n = night(q.1, &r); let a = n.filter { $0.0 == .awake }.reduce(0) { $0 + $1.1 }
                if a > 0 { n = n.map { $0.0 == .awake ? ($0.0, max(1, ($0.1 * q.2 / a).rounded())) : $0 } }
                end = n
            } else { end = night(max(290, asleep), &r, wakeful: kind == .menopause ? 2.2 : kind == .afterBirth ? 4 : 1) }
            var t = at(x - 1, 720 + start), pieces: [SleepPiece] = []
            for (st, m) in end { let e = t.addingTimeInterval(m * 60); pieces.append(.init(st, t, e)); t = e }
            var fall = 28.5 - 0.24 * w + (y.contains("coffeeLate") ? (Self.index(x - 1, today - 34) == nil ? 3.5 : 9) : -1) + 4.2 * r.normal()
            if x == today { fall = 14 }
            d.sleep.append(.init(pieces: pieces, inBed: pieces[0].start.addingTimeInterval(-max(3, min(44, fall)).rounded() * 60), source: watch))
            if kind == .afterBirth, r.unit() < 0.7 { let a = at(x, 13 * 60 + 40 * r.unit()); d.sleep.append(.init(pieces: [.init(.light, a, a.addingTimeInterval(45 * 60))], source: watch)) }
            if kind == .everyday, x == today - 4 { let a = at(x, 14 * 60 + 20); d.sleep.append(.init(pieces: [.init(.light, a, a.addingTimeInterval(26 * 60))], source: watch)) }

            // Overnight signs
            let trend = ago < 180 ? 55.3 + ago * 0.0275 : 60.3 + 0.7 * sin(ago / 40), drink = y.contains("alcohol") ? 1.0 : 0
            var rest = trend + 1.6 * r.normal() + drink * 2.2 + (late(x) ? 0.8 : -0.5), vari = 58 + 5.5 * r.normal() - drink * 9 - (late(x) ? 2 : -1), breath = 14.2 + 0.28 * r.normal() + (late(x) ? 0.1 : 0), temp = 36.1 + 0.09 * r.normal() + (late(x) ? 0.2 : 0), oxy = 97 + 0.55 * r.normal()
            if x == today { rest = 56; vari = 61; breath = 14.2; temp = 36.16 + (late(x) ? 0.12 : 0); oxy = 97.2 }
            if kind == .unusual, ago <= 1 { rest += ago == 0 ? 12 : 6; vari -= ago == 0 ? 24 : 11; breath += ago == 0 ? 1.7 : 0.8; temp += ago == 0 ? 0.62 : 0.35 }
            if kind == .pregnant { let k = max(0, 160 - ago) / 160; rest += 11 * k; vari -= 14 * k; breath += 1.4 * k; temp += 0.25 * min(1, k * 3) }
            if kind == .afterBirth { let k = min(1, ago / 42); rest += 7 * k; vari -= 9 * k }
            if kind == .menopause { temp += 0.12 * r.normal() }
            d.set(.restingHeart, x, rest.rounded()); d.set(.sleepingHeart, x, ((rest - 1 + 0.4 * r.normal()) * 10).rounded() / 10); d.set(.variation, x, vari.rounded()); d.set(.breathing, x, (breath * 10).rounded() / 10); d.set(.wristTemp, x, (temp * 100).rounded() / 100); d.set(.oxygen, x, min(100, oxy).rounded())
        }

        // Workouts. This week's have set minutes at each level, and their heart rate is shaped to match.
        let limits = HeartLimits(d, rec.profile, today)
        func trace(_ n: Int, _ lo: Double, _ hi: Double, _ f: (Double) -> Double) -> [Double] { (0..<n).map { i in let t = Double(i) / Double(max(1, n - 1)); return (lo + (hi - lo) * f(t) + 1.6 * sin(Double(i) * 0.8)).rounded() } }
        func add(_ a: Activity, _ day: Day, _ minute: Double, _ mins: Double, km: Double? = nil, effort: [Double]? = nil, felt: Int? = nil, name: String? = nil, _ lo: Double, _ hi: Double, _ f: (Double) -> Double) {
            guard at(day, minute + mins) <= now else { return }
            let n = Int(mins)
            var w = Workout(activity: a, start: at(day, minute), minutes: mins, km: km, kcal: (mins * (a == .run ? 9.6 : a == .walk ? 4.3 : 6.4)).rounded(), step: 60, heart: effort.map { fit(trace(n, lo, hi, f), $0, limits) } ?? trace(n, lo, hi, f), felt: felt, source: watch, name: name)
            w.id = UUID(uuid: (0x50, 0x43, UInt8(truncatingIfNeeded: day.n >> 8), UInt8(truncatingIfNeeded: day.n), UInt8(truncatingIfNeeded: Int(minute) >> 8), UInt8(truncatingIfNeeded: Int(minute)), 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, 1))
            if let k = km { let p = mins / k; w.pace = (0..<n).map { i in let t = Double(i) / Double(n); return p * (1 - 0.012 * sin(t * 5.2) + 0.014 * sin(Double(i) * 0.9)) }; let m = Stats.mean(w.pace.map { 1 / $0 }); w.pace = w.pace.map { $0 * m * p } }
            if a == .run { w.cadence = 168 + (4 * r.normal()).rounded(); w.stride = 0.98; w.contact = 252; w.bounce = 9.1; w.power = 214; w.climb = (km ?? 0) * 11 }
            d.workouts.append(w)
        }
        let warm: (Double) -> Double = { 0.86 * (1 - exp(-$0 * 7)) + 0.14 * $0 }, wave: (Double) -> Double = { t in min(1, t * 8) * (0.55 + 0.45 * sin(t * 6 * 2 * .pi)) }
        /// Straight lines between points, for a run that slowly gets harder.
        func through(_ p: [(Double, Double)]) -> (Double) -> Double { { t in guard let i = p.firstIndex(where: { $0.0 >= t }), i > 0 else { return p[0].1 }; let a = p[i - 1], b = p[i]; return a.1 + (b.1 - a.1) * (t - a.0) / (b.0 - a.0) } }
        let evening = through([(0, 0), (0.1, 0.42), (0.28, 0.68), (0.34, 0.8), (0.87, 0.93), (1, 1)]), long = through([(0, 0), (0.08, 0.34), (0.34, 0.62), (0.38, 0.74), (0.89, 0.92), (1, 1)])
        for x in days(first, today) where kind != .newcomer {
            let ago = today - x, wd = x.weekday, more = ago < 120 ? 1.0 : 0.72
            if ago == 0 { add(.walk, x, 12 * 60 + 10, 32, km: 2.7, effort: [32, 0, 0, 0], 88, 107, warm); add(.strength, x, 17.5 * 60, 45, effort: [20, 19, 6, 0], name: "Strength", 88, 138, wave); continue }
            if ago == 6 { add(.strength, x, 17.5 * 60, 45, effort: [20, 19, 6, 0], felt: 6, name: "Strength", 88, 138, wave); continue }
            if ago == 5 { add(.walk, x, 12 * 60 + 10, 34, km: 2.9, effort: [34, 0, 0, 0], felt: 2, 88, 108, warm); continue }
            if ago == 4 { add(.run, x, 9 * 60, 62, km: 10.1, effort: [22, 34, 6, 0], felt: 6, name: "Long run", 98, 157, long); continue }
            if ago == 3 { continue }
            if ago == 2 { add(.intervals, x, 18 * 60, 38, effort: [14, 8, 10, 6], felt: 8, name: "Intervals", 96, 176, wave); continue }
            if ago == 1 { add(.walk, x, 12 * 60 + 10, 30, km: 2.6, effort: [30, 0, 0, 0], felt: 2, 88, 106, warm); add(.run, x, 18 * 60 + 10, 31, km: 5.15, effort: [9, 19, 3, 0], felt: 5, name: "Evening run", 98, 159, evening); continue }
            let p = [0.72, 0.8, 0.55, 0.78, 0.42, 0.88, 0.3][wd - 1] * more
            guard r.unit() < p, kind != .afterBirth || r.unit() < 0.35 else { continue }
            let speed = 5.98 + Double(min(ago, 200)) * 0.0021
            switch (wd, kind) {
            case (_, .pregnant), (_, .afterBirth): add(.walk, x, 12 * 60, (22 + 22 * r.unit()).rounded(), km: 2.4, felt: 3, 92, 118, warm)
            case (1, _), (4, _): add(.strength, x, 17.5 * 60, (38 + 14 * r.unit()).rounded(), felt: 6, name: "Strength", 86, 140, wave)
            case (6, _): let m = (40 + 26 * r.unit()).rounded(); add(.run, x, 9 * 60, m, km: (m / (speed + 0.2) * 100).rounded() / 100, felt: 6, name: "Long run", 104, 151, warm)
            case (2, _): let m = (24 + 12 * r.unit()).rounded(); add(.run, x, 18 * 60, m, km: (m / speed * 100).rounded() / 100, felt: 5, 106, 156, warm)
            case (7, _): add(.yoga, x, 10 * 60, 40, felt: 3, 74, 96, wave)
            case (3, _): add(.cycle, x, 17.5 * 60, (35 + 20 * r.unit()).rounded(), km: 14, felt: 5, 98, 148, warm)
            default: add(.walk, x, 12 * 60, (24 + 24 * r.unit()).rounded(), km: 2.7, felt: 2, 88, 110, warm)
            }
        }

        // Daily totals
        for x in days(first, today) {
            let ago = Double(today - x), part = x == today ? max(0.04, min(1, (Double(cal.minuteOfDay(now)) - 420) / 840)) : 1, w = walked[x]!, act = d.workouts.filter { Day($0.start, cal) == x }
            let run = act.filter { $0.activity == .run }.reduce(0) { $0 + ($1.km ?? 0) }
            let steps = (3300 + 104 * w + 1150 * run + 900 * r.normal()) * part
            d.set(.steps, x, max(120, steps).rounded()); d.set(.distance, x, max(0.1, steps * 0.00074)); d.set(.flights, x, (max(0, 6 + 4 * r.normal()) * part).rounded())
            d.set(.activeEnergy, x, (310 + 3.1 * w + act.reduce(0) { $0 + ($1.kcal ?? 0) } + 40 * r.normal()) * part); d.set(.restingEnergy, x, (1415 + 12 * r.normal()) * (x == today ? 0.31 : 1))
            d.set(.exerciseMinutes, x, ((w * 0.5 + act.reduce(0) { $0 + $1.minutes }) * part).rounded()); d.set(.standMinutes, x, (168 + 30 * r.normal()) * part)
            guard x != today || kind == .newcomer else { continue }
            d.set(.walkingHeart, x, (94 + 2.5 * r.normal() + min(ago, 180) * 0.02).rounded()); d.set(.daylight, x, max(4, (yes[x]!.contains("sunlight") ? 62 : 24) + 14 * r.normal() + 18 * cos((Double(x.n % 365) - 200) / 365 * 2 * .pi)).rounded())
            d.set(.noise, x, 66 + 4 * r.normal()); d.set(.headphones, x, 71 + 4 * r.normal())
            d.set(.walkingSpeed, x, 4.95 - min(ago, 200) * 0.0011 + 0.13 * r.normal()); d.set(.stepLength, x, 71 + 1.3 * r.normal()); d.set(.asymmetry, x, max(0, 1.6 + 0.8 * r.normal())); d.set(.doubleSupport, x, 28.2 + 0.7 * r.normal())
            if x.n % 7 == 0 { d.set(.steadiness, x, 92 + 2 * r.normal()) }
            if x.n % 4 == 0 { d.set(.fitness, x, ((40.9 - min(ago, 320) * 0.0088 + 0.3 * r.normal()) * 10).rounded() / 10) }
            if act.contains(where: { $0.activity == .run }) { d.set(.heartRecovery, x, (31 - min(ago, 200) * 0.02 + 2.5 * r.normal()).rounded()) }
            if r.unit() < 0.72 { d.set(.weight, x, ((66.8 + min(ago, 300) * 0.0075 + 0.38 * r.normal() + (late(x) ? 0.35 : 0)) * 10).rounded() / 10); if x.n % 3 == 0 { d.set(.bodyFat, x, 26.2 + min(ago, 300) * 0.006 + 0.4 * r.normal()); d.set(.leanMass, x, 49.2 - min(ago, 300) * 0.0012 + 0.2 * r.normal()) } }
            if ago < 100 {
                let k = 1980 + 210 * r.normal() + (x.isWeekend ? 180 : 0)
                d.set(.energyIn, x, k.rounded()); d.set(.protein, x, (k * 0.19 / 4).rounded()); d.set(.carbs, x, (k * 0.46 / 4).rounded()); d.set(.fat, x, (k * 0.35 / 9).rounded()); d.set(.fiber, x, max(8, 24 + 6 * r.normal()).rounded()); d.set(.sugar, x, 52 + 10 * r.normal()); d.set(.sodium, x, 2250 + 300 * r.normal())
                d.set(.water, x, max(700, 1850 + 380 * r.normal() + Double(act.count) * 220).rounded()); d.set(.caffeine, x, yes[x]!.contains("coffeeLate") ? 230 : 135); d.set(.alcohol, x, yes[x]!.contains("alcohol") ? (1 + (r.unit() * 1.6).rounded()) : 0)
            }
        }

        // Heart rate through the day, last five weeks
        let tense: [[Double]] = [[2.1, 3.8, 5.2, 4.6, 5.4, 4.0, 2.8, 2.0], [2.4, 4.4, 5.8, 5.1, 7.2, 6.4, 3.4, 2.2], [2.0, 3.6, 4.4, 4.0, 4.8, 3.9, 2.6, 1.9], [2.6, 4.7, 6.0, 5.6, 8.1, 6.9, 3.6, 2.4], [2.2, 3.9, 4.6, 4.1, 4.4, 3.2, 2.2, 2.4], [2, 1.8, 2.4, 2.9, 2.6, 2.2, 2.8, 3.0], [2, 1.6, 2.0, 2.2, 2.4, 2.1, 2.6, 3.1]]
        let book = SleepBook(d.sleep, cal)
        for x in days(max(first, today - 100), today) {
            var h = DayHeart()
            let zero = x.date(cal), rest = d[.restingHeart, x] ?? 56, spans = [x, x + 1].compactMap { book[$0] }.flatMap { [$0.main] + $0.naps }
            let act = d.workouts.filter { $0.start < zero.addingTimeInterval(86_400) && $0.end > zero }, charge = x.isWeekend ? 6 * 12..<8 * 12 : 21 * 12..<21 * 12 + 9
            var drift = 0.0
            for i in 0..<288 {
                let t = zero.addingTimeInterval(Double(i) * 300)
                guard t < now else { break }
                drift = drift * 0.86 + 1.1 * r.normal()
                var v: Double, st = 0.0
                if let sl = spans.first(where: { t >= $0.start && t < $0.end }) {
                    let k = t.timeIntervalSince(sl.start) / max(1, sl.end.timeIntervalSince(sl.start))
                    v = rest + 7 - 9 * sin(min(1, k * 1.32) * .pi / 2) + (k > 0.7 ? (k - 0.7) * 16 : 0) + drift * 0.6
                } else if let w = act.first(where: { t >= $0.start.addingTimeInterval(-150) && t < $0.end }) {
                    let j = max(0, min(w.heart.count - 1, Int(t.timeIntervalSince(w.start) / 60))); v = w.heart[j]; st = [.walk, .run, .hike].contains(w.activity) ? (w.activity == .run ? 830 : 560) : 60
                } else {
                    let b = i / 24 - 3, level = (0..<8).contains(b) ? tense[x.weekday - 1][b] : 2
                    v = rest + 9.5 + (level - 3.6) * 2.35 + drift
                    if act.contains(where: { t >= $0.end && t < $0.end.addingTimeInterval(40 * 60) }) { v += 12 }
                    let k = Double(i * 5 - 730), brisk = walked[x] ?? 0
                    if k >= 0, k < brisk, !act.contains(where: { $0.activity == .walk || $0.activity == .hike }) { st = 545; v = 101 + 3 * r.normal() }
                    else if r.unit() < (i > 84 && i < 252 ? 0.17 : 0.03) { st = 60 + 190 * r.unit(); v += 13 + 8 * r.unit() }
                }
                h.steps[i] = UInt16(max(0, st))
                if charge.contains(i), !spans.contains(where: { t >= $0.start && t < $0.end }) { continue }
                h.bins[i] = UInt8(max(40, min(200, v)))
            }
            for k in 0..<24 {
                let b = h.bins[(k * 12)..<(k * 12 + 12)].filter { $0 > 0 }.map(Double.init)
                guard let lo = b.min(), let hi = b.max() else { continue }
                let inWorkout = act.contains { $0.start < zero.addingTimeInterval(Double(k + 1) * 3600) && $0.end > zero.addingTimeInterval(Double(k) * 3600) }
                let top = act.filter { $0.start < zero.addingTimeInterval(Double(k + 1) * 3600) && $0.end > zero.addingTimeInterval(Double(k) * 3600) }.compactMap(\.topHeart).max()
                h.low[k] = UInt8(max(42, lo - 2)); h.high[k] = UInt8(min(200, inWorkout ? max(hi, top ?? 0) : hi + 5))
            }
            d.heart[x] = h
        }

        // Check-ins
        for x in days(max(first, today - 92), today - 1) where x == today - 1 || r.unit() < 0.88 {
            var c = CheckIn(); let y = yes[x]!, prev = yes[x - 1] ?? [], bad = prev.contains("alcohol") ? 0.7 : 0
            let e = 3.5 - bad + (prev.contains("sunlight") ? 0.25 : 0) + 0.7 * r.normal()
            c.energy = Int(max(1, min(5, e.rounded()))); c.mood = Int(max(1, min(5, (3.7 - bad * 0.6 + 0.7 * r.normal()).rounded())))
            let level = Stats.mean(Array(tense[x.weekday - 1][2..<6]))
            c.stress = Int(max(1, min(5, (level / 2 + 0.6 * r.normal()).rounded()))); c.feeling = e > 3.6 ? .good : e > 2.4 ? .okay : .rough; c.sleepLiked = Int(max(1, min(5, (3.6 + 0.8 * r.normal()).rounded())))
            if x == today - 2 { c.stress = 4; c.note = "Long day of meetings." }
            for id in ["coffeeLate", "alcohol", "mealLate", "screens", "sunlight"] where x == today - 1 || r.unit() < 0.93 { c.habits[id] = y.contains(id) ? .yes : .no }
            c.at = at(x, 21 * 60)
            rec.checkIns[x] = c
        }
        if kind == .newcomer { d.readAt = now; d.sources = source(first, today, watch); return (d, rec) }

        // Strength log
        let plan: [[(String, Double, Int)]] = [[("squat", 52, 5), ("bench", 34, 6), ("dumbbellRow", 18, 8)], [("deadlift", 66, 5), ("overhead", 22, 6), ("pulldown", 36, 8), ("plank", 0, 45)]]
        for (n, w) in d.workouts.filter({ $0.activity == .strength && today - Day($0.start, cal) <= 150 }).enumerated() {
            let ago = Double(today - Day(w.start, cal)), up = (150 - ago) / 150
            rec.lifts.append(.init(id: w.id, start: w.start, minutes: w.minutes, entries: plan[n % 2].map { e, kg, reps in
                let k = kg == 0 ? 0 : ((kg * (1 + 0.24 * up) + 0.7 * r.normal()) / 1.25).rounded() * 1.25
                return .init(exercise: e, sets: (0..<3).map { i in .init(kg: k, reps: max(3, reps + (i == 2 ? (e == "plank" ? -5 : -1) : 0)), left: 3 - i) })
            }, felt: 6, name: n % 2 == 0 ? "Squat day" : "Deadlift day"))
        }
        rec.routines = [.init(name: "Squat day", exercises: ["squat", "bench", "dumbbellRow"]), .init(name: "Deadlift day", exercises: ["deadlift", "overhead", "pulldown", "plank"])]

        // Heart recordings and blood pressure
        for (i, ago) in [3, 31, 74].enumerated() { d.recordings.append(.init(at: at(today - ago, 9 * 60 + 14), average: [58, 61, 63][i], result: "sinus rhythm", wave: beatWave(bpm: [58, 61, 63][i]), rate: 128)) }
        for k in 0..<26 { let x = today - (3 + k * 5); d.pressure.append(.init(at: at(x, 7 * 60 + 40), upper: (117 + 4.5 * r.normal() + Double(k) * 0.12).rounded(), lower: (75 + 3.2 * r.normal() + Double(k) * 0.08).rounded(), pulse: 60, source: "Blood pressure cuff")) }
        d.pressure.sort { $0.at < $1.at }
        for k in 0..<8 { var g: [Double] = [], p = 0.0; for i in 0..<70 { p = 0.55 * p + 24 * r.normal(); g.append(1020 + 34 * sin(Double(i) * 0.42) + p) }; if k == 3 { g[30] = 610 }; d.beats.append(.init(at: at(today - k, 3 * 60 + 12), gaps: g.map { ($0 * 10).rounded() / 10 }, source: watch)) }

        // Labs
        func lab(_ ago: Int, _ v: [(String, Double, Double?, Double?)]) { rec.labs.append(.init(day: today - ago, lab: "Example Lab", values: v.map { let m = Marker.byID[$0.0]!; return .init(marker: m.id, printedName: m.name, value: $0.1, unit: m.unit, low: $0.2, high: $0.3) })) }
        lab(512, [("chol", 208, nil, 200), ("ldl", 131, nil, 100), ("hdl", 52, 50, nil), ("trig", 124, nil, 150), ("glucose", 94, 65, 99), ("a1c", 5.5, nil, 5.7), ("vitd", 21, 30, 100), ("ferritin", 18, 16, 154), ("tsh", 2.1, 0.4, 4.5), ("hgb", 12.9, 11.7, 15.5)])
        lab(316, [("chol", 199, nil, 200), ("ldl", 122, nil, 100), ("hdl", 55, 50, nil), ("trig", 110, nil, 150), ("glucose", 91, 65, 99), ("a1c", 5.4, nil, 5.7), ("vitd", 33, 30, 100), ("ferritin", 27, 16, 154), ("b12", 480, 200, 1100)])
        lab(48, [("chol", 186, nil, 200), ("ldl", 108, nil, 100), ("hdl", 60, 50, nil), ("trig", 92, nil, 150), ("glucose", 88, 65, 99), ("a1c", 5.3, nil, 5.7), ("vitd", 41, 30, 100), ("ferritin", 38, 16, 154), ("tsh", 1.9, 0.4, 4.5), ("hgb", 13.4, 11.7, 15.5), ("creat", 0.82, 0.5, 0.97), ("alt", 17, 6, 29), ("crp", 0.6, nil, 3)])

        rec.goals = [.init(kind: .sleepHours(7), perWeek: 5, since: today - 60), .init(kind: .strengthDays(2), perWeek: 2, since: today - 60), .init(kind: .activeMinutes(150), perWeek: 7, since: today - 60)]
        rec.medicines = [.init(name: "Vitamin D", amount: "1 tablet", times: [8 * 60], supplement: true, from: today - 500)]
        for x in days(today - 40, today - 1) where r.unit() < 0.9 { rec.taken[x] = [rec.medicines[0].id.uuidString + "@480"] }
        for x in days(today - 60, today - 1) where r.unit() < 0.25 { rec.entries.append(.init(metric: .mindful, value: 5, at: at(x, 21.5 * 60))) }

        // One finished test and one under way
        var done = Trial(habit: "coffeeLate", habitName: "Coffee after 2 PM", outcome: .fallAsleep, start: today - 34, plan: coffeeTest); done.ended = true
        for i in 0..<14 { done.did[done.start + i] = done.plan[i] }
        var going = Trial(habit: "sunlight", habitName: "Outside in the morning", outcome: .fallAsleep, start: today - 5, plan: lightTest)
        for i in 0..<5 { going.did[going.start + i] = yes[going.start + i]!.contains("sunlight") }
        rec.trials = [done, going]

        rec.settings.follows.formUnion([.labs, .weight])
        switch kind {
        case .pregnant: rec.pregnancy = .init(due: today + 112); rec.settings.follows.insert(.pregnancy); d.flow = [:]
        case .afterBirth: rec.pregnancy = .init(due: today - 40, born: today - 44); rec.pregnancy?.feeding = true; rec.freshStart = today - 44; rec.settings.follows.insert(.pregnancy); d.flow = [:]
        case .menopause:
            rec.menopause.stage = .during; rec.menopause.therapySince = today - 38; rec.settings.follows.insert(.menopause)
            for x in days(today - 84, today) { let n = Int((x > today - 38 ? 1.1 : 2.8) + 1.1 * r.normal()); for k in 0..<max(0, n) { let night = r.unit() < 0.42, m = night ? 60 + 280 * r.unit() : 600 + 660 * r.unit(); if at(x, m) < now { rec.menopause.flashes.append(.init(at: at(x, m + Double(k)), strength: 1 + Int(r.unit() * 3), night: night)) } } }
        default: break
        }
        d.readAt = now; d.sources = source(first, today, watch)
        return (d, rec)
    }

    static func index(_ d: Day, _ start: Day) -> Int? { let i = d - start; return (0..<14).contains(i) ? i : nil }

    static func source(_ a: Day, _ b: Day, _ w: String) -> [SourceInfo] {
        [.init(name: w, device: "Series 11", kinds: ["Heart rate", "Sleep", "Workouts", "Breathing asleep"], first: a, last: b, count: 182_440), .init(name: "iPhone", device: nil, kinds: ["Steps", "Walking"], first: a, last: b, count: 21_310)]
    }

    /// A drawn heartbeat, in millivolts, 10 seconds at 128 samples a second.
    static func beatWave(bpm: Double) -> [Float] {
        let per = 60 / bpm
        func g(_ x: Double, _ m: Double, _ s: Double, _ a: Double) -> Double { a * exp(-(x - m) * (x - m) / (2 * s * s)) }
        return (0..<1280).map { i in
            let t = Double(i) / 128, x = t.truncatingRemainder(dividingBy: per)
            var v = g(x, 0.18, 0.028, 0.13)
            v += g(x, 0.335, 0.009, -0.12)
            v += g(x, 0.36, 0.0115, 1.08)
            v += g(x, 0.388, 0.010, -0.27)
            v += g(x, 0.60, 0.045, 0.27)
            v += 0.012 * sin(t * 9)
            return Float(v)
        }
    }
}
