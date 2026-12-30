import SwiftUI
import Charts
import PulseEngine

// MARK: Today

/// The last 24 hours as a ring: asleep, moving or resting. Only the color carries meaning, and moving stands out a little.
struct DayRing: View {
    let marks: [Analysis.RingMark], nowMinute: Int
    var body: some View {
        Canvas { c, size in
            let s = min(size.width, size.height) / 304, mid = CGPoint(x: size.width / 2, y: size.height / 2), r0 = 109 * s
            func p(_ r: CGFloat, _ m: Double) -> CGPoint { let a = m / 1440 * 2 * .pi - .pi / 2; return .init(x: mid.x + r * cos(a), y: mid.y + r * sin(a)) }
            for k in marks {
                let a = Double(k.minute) + 5, len = (k.kind == .off ? 3 : k.kind == .moving ? 30 : 20) * s
                var l = Path(); l.move(to: p(r0, a)); l.addLine(to: p(r0 + len, a))
                let (deep, soft): (Color, Color) = switch k.kind { case .asleep: (Ink.asleep, Ink.asleepSoft); case .moving: (Ink.move, Ink.moveSoft); case .resting: (Ink.rest, Ink.restSoft); case .off: (Ink.axis.opacity(0.35), Ink.axis.opacity(0.35)) }
                c.stroke(l, with: .linearGradient(.init(colors: [deep, soft]), startPoint: p(r0, a), endPoint: p(r0 + len, a)), style: .init(lineWidth: 3.3 * s, lineCap: .round))
            }
            for (m, t) in [(0.0, "12 AM"), (360, "6 AM"), (720, "12 PM"), (1080, "6 PM")] {
                c.draw(Text(t).font(.system(size: 11 * s, weight: .semibold)).foregroundStyle(Ink.axis), at: p(r0 - (m.truncatingRemainder(dividingBy: 720) == 0 ? 16 : 23) * s, m))
            }
            let n = p(r0 - 5 * s, Double(nowMinute))
            let dot = Path(ellipseIn: .init(x: n.x - 6 * s, y: n.y - 6 * s, width: 12 * s, height: 12 * s))
            c.stroke(dot, with: .color(Ink.page), lineWidth: 4 * s); c.fill(dot, with: .color(Ink.main))
            // Where an hour is written, the dot alone is clear enough. Text is wide, so top and bottom need more room.
            if ![(0, 85), (360, 45), (720, 85), (1080, 45), (1440, 85)].contains(where: { abs($0.0 - nowMinute) < $0.1 }) {
                c.draw(Text("Now").font(.system(size: 12 * s, weight: .bold)).foregroundStyle(Ink.main), at: p(r0 - 25 * s, Double(nowMinute)))
            }
        }.accessibilityHidden(true)
    }
}

/// Last night's stages as a small strip for a tile or widget.
struct MiniNight: View {
    let night: SleepSession
    var body: some View {
        Canvas { c, z in
            let total = night.end.timeIntervalSince(night.start), h = z.height / 4
            for p in night.pieces {
                let x = z.width * p.start.timeIntervalSince(night.start) / total, w = max(2, z.width * p.end.timeIntervalSince(p.start) / total - 0.7)
                let r = CGRect(x: x, y: CGFloat(StageChart.lane(p.stage)) * h, width: w, height: h * 0.86)
                c.fill(Path(roundedRect: r, cornerRadius: min(3, w / 2)), with: .linearGradient(.init(colors: StageChart.colors(p.stage)), startPoint: r.origin, endPoint: .init(x: r.minX, y: r.maxY)))
            }
        }.accessibilityHidden(true)
    }
}

/// A short line inside its usual band.
struct MiniBand: View {
    let values: [Double], low: Double, high: Double
    var ink: Color = .white
    var dot: Color = .white
    var body: some View {
        let lo = min(low, values.min() ?? low), hi = max(high, values.max() ?? high), pad = max(0.5, (hi - lo) * 0.15)
        Chart {
            RectangleMark(yStart: .value("", low), yEnd: .value("", high)).foregroundStyle(ink.opacity(0.17)).cornerRadius(8)
            ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                LineMark(x: .value("", i), y: .value("", v)).interpolationMethod(.monotone).lineStyle(.init(lineWidth: 2.6, lineCap: .round)).foregroundStyle(LinearGradient(colors: [ink.opacity(0.45), ink], startPoint: .leading, endPoint: .trailing))
            }
            if let l = values.last { PointMark(x: .value("", values.count - 1), y: .value("", l)).symbolSize(70).foregroundStyle(dot) }
        }
        .chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(domain: (lo - pad)...(hi + pad)).chartXScale(domain: -0.4...(Double(max(1, values.count - 1)) + 0.5)).accessibilityHidden(true)
    }
}

/// Five signs, each a bar that is this person's own usual range.
struct SignBars: View {
    let signs: [SignReading], words: Words
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        if type.isAccessibilitySize {
            VStack(spacing: 14) { ForEach(signs) { s in VStack(alignment: .leading, spacing: 4) { HStack { Text(words.signName(s.sign)); Spacer(); Text(words.signValue(s)).fontWeight(.semibold) }.font(.subheadline); RangeBar(low: s.usual.low, high: s.usual.high, value: s.value, tone: .recovery) } } }
        } else {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading) { Text("High"); Spacer(); Text("Low") }.font(.caption2.weight(.medium)).foregroundStyle(Ink.axis).frame(width: 30, height: 74, alignment: .leading)
                ForEach(signs) { s in
                    VStack(spacing: 5) {
                        ZStack {
                            Capsule().fill(LinearGradient(colors: [Tone.recovery.mark.opacity(0.36), Tone.recovery.mark.opacity(0.12)], startPoint: .top, endPoint: .bottom)).frame(width: 26, height: 66)
                            Circle().fill(s.inside ? AnyShapeStyle(LinearGradient(colors: [Tone.recovery.soft, Tone.recovery.mark], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Ink.low))
                                .overlay { Circle().strokeBorder(Ink.card, lineWidth: 2.5) }.frame(width: 19, height: 19)
                                .offset(y: 22 - 44 * min(1.28, max(-0.28, s.usual.position(s.value))))
                        }.frame(height: 80)
                        Text(words.signValue(s)).font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.7)
                        Text(words.signShort(s.sign)).font(.caption2.weight(.medium)).foregroundStyle(Ink.sub).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity)
                    .drawnText().accessibilityElement(children: .ignore).accessibilityLabel("\(words.signName(s.sign)), \(words.signLong(s)), \(s.inside ? "in your usual range" : s.distance > 0 ? "higher than usual" : "lower than usual")")
                }
            }
        }
    }
}

// MARK: Sleep

struct StageChart: View {
    let night: SleepSession, words: Words
    static func lane(_ s: SleepStage) -> Int { switch s { case .awake: 0; case .rem: 1; case .light, .asleep: 2; case .deep: 3 } }
    static func colors(_ s: SleepStage) -> [Color] { switch s { case .awake: StageInk.awake; case .rem: StageInk.rem; case .light, .asleep: StageInk.light; case .deep: StageInk.deep } }

    var body: some View {
        let total = night.end.timeIntervalSince(night.start)
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach([(SleepStage.awake, "Awake"), (.rem, "REM"), (.light, "Light"), (.deep, "Deep")], id: \.1) { s, n in
                    VStack(alignment: .leading, spacing: 0) { Text(n).font(.footnote.weight(.medium)).opacity(0.88); Text(words.hm(night.minutes(s))).font(.subheadline.weight(.bold)) }.lineLimit(1).minimumScaleFactor(0.6).frame(height: 50, alignment: .topLeading)
                }
            }.frame(width: 60, alignment: .leading)
            VStack(spacing: 6) {
                GeometryReader { g in
                    let x = { (d: Date) in g.size.width * CGFloat(d.timeIntervalSince(night.start) / total) }
                    ZStack(alignment: .topLeading) {
                        ForEach(hours, id: \.0) { d, _ in Rectangle().fill(.white.opacity(0.14)).frame(width: 1, height: 200).offset(x: x(d)) }
                        ForEach(Array(zip(night.pieces, night.pieces.dropFirst()).enumerated()), id: \.offset) { _, p in
                            let a = Self.lane(p.0.stage), b = Self.lane(p.1.stage), up = min(a, b), dn = max(a, b)
                            if dn > up { Rectangle().fill(LinearGradient(colors: [Self.colors(a < b ? p.0.stage : p.1.stage)[1].opacity(0.6), Self.colors(a < b ? p.1.stage : p.0.stage)[0].opacity(0.6)], startPoint: .top, endPoint: .bottom)).frame(width: 2, height: CGFloat(dn - up) * 50 - 18).offset(x: x(p.1.start) - 1.5, y: CGFloat(up) * 50 + 30) }
                        }
                        ForEach(night.pieces, id: \.start) { p in
                            let w = max(3.5, x(p.end) - x(p.start) - 1)
                            RoundedRectangle(cornerRadius: min(9, w / 2), style: .continuous).fill(LinearGradient(colors: Self.colors(p.stage), startPoint: .top, endPoint: .bottom)).frame(width: w, height: 34).offset(x: x(p.start), y: CGFloat(Self.lane(p.stage)) * 50 + 4)
                        }
                        if let l = longestWake, l.minutes >= 8 {
                            Text("\(Int(l.minutes.rounded())) min").font(.caption.weight(.semibold)).fixedSize().offset(x: min(x(l.end) + 4, g.size.width - 44), y: 12)
                        }
                        ForEach(hours, id: \.0) { d, t in if x(d) > 22, x(d) < g.size.width - 20 { Text(t).font(.caption.weight(.medium)).opacity(0.86).fixedSize().frame(width: 60).offset(x: x(d) - 30, y: 204) } }
                    }
                }.frame(height: 222)
                HStack { Text("Asleep \(words.time(night.start))"); Spacer(); Text("Up \(words.time(night.end))") }.font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .drawnText().accessibilityElement(children: .ignore)
        .accessibilityLabel("Your night from \(words.time(night.start)) to \(words.time(night.end)). Deep \(words.longHM(night.minutes(.deep))), REM \(words.longHM(night.minutes(.rem))), light \(words.longHM(night.minutes(.light))), awake \(words.longHM(night.awake)).")
    }
    private var longestWake: SleepPiece? { night.pieces.filter { $0.stage == .awake }.max { $0.minutes < $1.minutes } }
    private var hours: [(Date, String)] {
        let cal = words.calendar, first = cal.dateInterval(of: .hour, for: night.start)!.end, step = night.end.timeIntervalSince(night.start) > 5 * 3600 ? 2 : 1
        return stride(from: 0, to: 14, by: 1).compactMap { i in
            let d = first.addingTimeInterval(Double(i) * 3600)
            guard d < night.end, cal.component(.hour, from: d) % step == 0 else { return nil }
            return (d, words.hour(Double(cal.minuteOfDay(d))))
        }
    }
}

/// Rows from the top down. Named rows of a chart don't line up with their bars, so each row has a number and its name is written next to it.
private func rows(_ n: Int) -> ClosedRange<Double> { (0.45 - Double(max(n, 1)))...0.55 }
private struct RowName: View {
    let day: Day, on: Bool, words: Words
    var body: some View { Text(words.shortWeekday(day)).font(.footnote.weight(on ? .bold : .medium)).foregroundStyle(on ? Ink.main : Ink.sub) }
}
/// When a week of nights began and ended.
struct WeekNights: View {
    let nights: [Night], book: SleepBook, words: Words, today: Day
    var body: some View {
        let a = nights.map { book.asleepAt($0) }, e = nights.map { book.upAt($0) }
        let lo = ((a.min() ?? 660) / 60 - 0.3).rounded(.down) * 60, hi = ((e.max() ?? 1140) / 60 + 0.3).rounded(.up) * 60
        Chart {
            if let x = a.min(), let y = a.max() { RectangleMark(xStart: .value("", x), xEnd: .value("", max(y, x + 4))).foregroundStyle(Tone.sleep.mark.opacity(0.16)) }
            ForEach(nights) { n in
                let on = n.day == today, row = -Double(nights.firstIndex { $0.day == n.day } ?? 0)
                BarMark(xStart: .value("Asleep", book.asleepAt(n)), xEnd: .value("Up", book.upAt(n)), y: .value("Day", row), height: .fixed(20))
                    .cornerRadius(10)
                    .foregroundStyle(LinearGradient(colors: on ? [Color(0x1B36A8, 0xFFFFFF), Color(0x4A8BFF, 0xA9C5FF)] : [Color(0x7CAAFF, 0x274F9F), Color(0x7ED6F1, 0x1F7F9E)], startPoint: .leading, endPoint: .trailing))
                    .annotation(position: .overlay, alignment: .trailing) { Text(words.hm(n.asleep)).font(.caption.weight(.semibold)).foregroundStyle(on ? Color(0xFFFFFF, 0x04122E) : Color(0x0A2350, 0xFFFFFF)).padding(.trailing, 9) }
            }
        }
        .chartXScale(domain: lo...hi)
        .chartXAxis { AxisMarks(position: .top, values: Array(stride(from: lo, through: hi, by: 120))) { v in AxisGridLine().foregroundStyle(Ink.grid); AxisValueLabel(anchor: .top) { if let m = v.as(Double.self) { Text(words.hour(m - 720)).font(.caption2.weight(.medium)).foregroundStyle(Ink.axis) } } } }
        .chartYScale(domain: rows(nights.count))
        .chartYAxis { AxisMarks(position: .leading, values: nights.indices.map { -Double($0) }) { v in AxisValueLabel { if nights.indices.contains(v.index) { RowName(day: nights[v.index].day, on: nights[v.index].day == today, words: words) } } } }
        .frame(height: CGFloat(nights.count) * 32 + 26)
        .drawnText().accessibilityElement(children: .ignore)
        .accessibilityLabel(nights.map { "\(words.weekday($0.day)): asleep \(words.pastNoon(book.asleepAt($0))), up \(words.pastNoon(book.upAt($0))), \(words.longHM($0.asleep))" }.joined(separator: ". "))
    }
}

/// Four weeks of nights as thin lines down the page. Even edges mean regular sleep.
struct NightRaster: View {
    let nights: [Night], book: SleepBook, words: Words
    var body: some View {
        let from = 540.0, to = 1380.0 // 9 PM to 11 AM
        VStack(spacing: 6) {
            Canvas { c, z in
                let n = CGFloat(max(1, nights.count)), h = z.height / n
                for m in stride(from: from, through: to, by: 120) { let x = z.width * (m - from) / (to - from); c.fill(Path(CGRect(x: x, y: 0, width: 1, height: z.height)), with: .color(.white.opacity(0.14))) }
                for (i, k) in nights.enumerated() {
                    let base = book.asleepAt(k)
                    for p in k.main.pieces where p.stage != .awake {
                        let a = base + p.start.timeIntervalSince(k.main.start) / 60, b = base + p.end.timeIntervalSince(k.main.start) / 60
                        let x0 = z.width * (a - from) / (to - from), x1 = z.width * (b - from) / (to - from)
                        c.fill(Path(roundedRect: .init(x: x0, y: CGFloat(i) * h + h * 0.14, width: max(1, x1 - x0), height: h * 0.72), cornerRadius: h * 0.3), with: .color(k.day.isWeekend ? Color(hex: 0x8FF1FF) : p.stage == .deep ? .white : Color(hex: 0x93BAFF)))
                    }
                }
            }.frame(height: CGFloat(max(7, nights.count)) * 8.4)
            GeometryReader { g in
                ForEach([540.0, 720, 900, 1080, 1260], id: \.self) { m in Text(words.hour(m - 720)).fixedSize().offset(x: g.size.width * (m - from) / (to - from)) }
            }.font(.caption.weight(.medium)).opacity(0.86).frame(height: 16)
        }
        .drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Your last \(nights.count) nights, one line each, from falling asleep to waking up.")
    }
}

// MARK: Heart

/// Lowest to highest heart rate for each hour.
struct HourlyHeart: View {
    let heart: DayHeart, mark: (minute: Int, text: String)?, asleepUntil: Int?, words: Words
    var body: some View {
        let hi = max(120, (Double(heart.high.max() ?? 120) / 20).rounded(.up) * 20 + 0)
        Chart {
            ForEach(0..<24, id: \.self) { h in
                if heart.high[h] > 0 {
                    BarMark(x: .value("Hour", Double(h) + 0.5), yStart: .value("Lowest", Double(heart.low[h])), yEnd: .value("Highest", Double(max(heart.high[h], heart.low[h] + 4))), width: .fixed(9)).cornerRadius(4.5)
                        .foregroundStyle(LinearGradient(colors: [.white, Color(hex: 0xFF9FB2)], startPoint: .init(x: 0, y: -0.4), endPoint: .bottom))
                }
            }
            if let m = mark { let h = m.minute / 60; PointMark(x: .value("", Double(h) + 0.5), y: .value("", Double(heart.high[h]))).opacity(0).annotation(position: h > 12 ? .leading : .trailing, spacing: 6) { Text(m.text).font(.subheadline.weight(.bold)).foregroundStyle(.white).fixedSize() } }
            if let a = asleepUntil, a >= 120 { PointMark(x: .value("", Double(a) / 120), y: .value("", 74)).opacity(0).annotation(position: .overlay) { Text("Asleep").font(.footnote.weight(.semibold)).foregroundStyle(.white).fixedSize() } }
        }
        .chartXScale(domain: 0...24).chartYScale(domain: 40...hi)
        .chartXAxis { AxisMarks(values: [0.0, 6, 12, 18]) { v in AxisValueLabel(anchor: .topLeading) { if let h = v.as(Double.self) { Text(words.hour(h * 60)).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
        .chartYAxis { AxisMarks(position: .trailing, values: Array(stride(from: 40.0, through: hi, by: 40))) { v in AxisGridLine().foregroundStyle(.white.opacity(0.17)); AxisValueLabel { if let x = v.as(Double.self) { Text("\(Int(x))").font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
        .frame(height: 230)
        .drawnText().accessibilityElement(children: .ignore)
        .accessibilityLabel("Heart rate by hour. Lowest \(heart.low.filter { $0 > 0 }.min() ?? 0), highest \(heart.high.max() ?? 0) beats a minute.")
    }
}

/// A few seconds of a heart recording on faint graph paper.
struct BeatTrace: View {
    let recording: HeartRecording
    var seconds = 3.35, showBeat = true, color = Tone.heart.mark, height: CGFloat = 150
    var body: some View {
        let n = min(recording.wave.count, Int(seconds * recording.rate)), w = Array(recording.wave.prefix(n)), pts = w.enumerated().map { (Double($0.offset) / recording.rate, Double($0.element)) }
        let peaks = Self.peaks(w, recording.rate), lo = min(-0.45, pts.map(\.1).min() ?? -0.45), hi = max(1.25, (pts.map(\.1).max() ?? 1) + 0.15)
        Chart {
            ForEach(Array(stride(from: 0.0, through: seconds, by: 0.2).enumerated()), id: \.offset) { i, x in RuleMark(x: .value("", x)).lineStyle(.init(lineWidth: i % 5 == 0 ? 1 : 0.6)).foregroundStyle(color.opacity(i % 5 == 0 ? 0.26 : 0.14)) }
            ForEach(Array(stride(from: lo, through: hi, by: 0.28).enumerated()), id: \.offset) { _, y in RuleMark(y: .value("", y)).lineStyle(.init(lineWidth: 0.6)).foregroundStyle(color.opacity(0.14)) }
            ForEach(Array(pts.enumerated()), id: \.offset) { _, p in LineMark(x: .value("Seconds", p.0), y: .value("", p.1)).foregroundStyle(color).lineStyle(.init(lineWidth: 2.2, lineJoin: .round)) }
            if showBeat, peaks.count >= 3 { RuleMark(xStart: .value("", peaks[1] + 0.07), xEnd: .value("", peaks[2] - 0.07), y: .value("", hi - 0.2)).lineStyle(.init(lineWidth: 1.3)).foregroundStyle(Ink.main).annotation(position: .bottom, spacing: 3) { Text("one heartbeat").font(.caption2.weight(.semibold)).foregroundStyle(Ink.main) } }
        }
        .chartXScale(domain: 0...seconds).chartYScale(domain: lo...hi)
        .chartYAxis(.hidden)
        .chartXAxis { AxisMarks(values: Array(stride(from: 0.0, through: seconds, by: 1))) { v in AxisValueLabel { if let x = v.as(Double.self) { Text("\(Int(x)) sec").font(.caption2.weight(.medium)).foregroundStyle(Ink.axis) } } } }
        .frame(height: height).drawnText().accessibilityElement(children: .ignore).accessibilityLabel("The first \(Int(seconds)) seconds of your heart recording")
    }
    static func peaks(_ w: [Float], _ rate: Double) -> [Double] {
        guard let m = w.max(), m > 0 else { return [] }
        var o: [Double] = []
        for i in 1..<max(1, w.count - 1) where w[i] > 0.6 * m && w[i] >= w[i - 1] && w[i] > w[i + 1] && Double(i) / rate - (o.last ?? -1) > 0.3 { o.append(Double(i) / rate) }
        return o
    }
}

/// A long line with a filled fade. Touch it to read any point.
struct LongLine: View {
    struct P: Identifiable { var day: Day, value: Double; var id: Day { day } }
    let points: [P], tone: Tone, words: Words
    var band: (Double, Double)?
    var show: (Double) -> String
    var axis: (Double) -> String
    var height: CGFloat = 230
    var pickText: (Day) -> String
    var tall = false
    @State private var picked: Double?

    var body: some View {
        let v: [Double] = points.map(\.value) + (band.map { [$0.0, $0.1] } ?? []), lo0: Double = v.min() ?? 0, hi0: Double = v.max() ?? 1, pad: Double = max((hi0 - lo0) * 0.18, 0.5), lo: Double = lo0 - pad, hi: Double = hi0 + pad
        // Each label goes on the side the line leaves free.
        let dips: Bool = points.count > 3 && points[1...2].map(\.value).min()! < points[0].value, falls: Bool = points.count > 3 && points[points.count - 2].value > points[points.count - 1].value
        let first: Int = points.first?.day.n ?? 0, last: Int = max(points.last?.day.n ?? 1, first + 1)
        let near: P? = picked.flatMap { (p: Double) -> P? in points.min { (a: P, b: P) -> Bool in abs(Double(a.day.n) - p) < abs(Double(b.day.n) - p) } }
        Chart {
            if let b = band { RectangleMark(yStart: .value("", b.0), yEnd: .value("", b.1)).foregroundStyle(tone.mark.opacity(0.13)) }
            ForEach(points) { p in
                AreaMark(x: .value("Day", Double(p.day.n)), yStart: .value("", lo), yEnd: .value("Value", p.value)).interpolationMethod(.monotone).foregroundStyle(LinearGradient(colors: [tone.mark.opacity(0.28), tone.mark.opacity(0)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Day", Double(p.day.n)), y: .value("Value", p.value)).interpolationMethod(.monotone).lineStyle(.init(lineWidth: 3, lineCap: .round)).foregroundStyle(LinearGradient(colors: [tone.soft, tone.mark], startPoint: .leading, endPoint: .trailing))
            }
            if let l = points.last, near == nil { PointMark(x: .value("", Double(l.day.n)), y: .value("", l.value)).symbolSize(90).foregroundStyle(tone.mark).annotation(position: falls ? .bottom : .top, alignment: .trailing, spacing: 4) { Text(show(l.value)).font(.caption.weight(.bold)).foregroundStyle(Ink.main) } }
            if let f = points.first, near == nil, points.count > 3 { PointMark(x: .value("", Double(f.day.n)), y: .value("", f.value)).opacity(0).annotation(position: dips ? .top : .bottom, alignment: .leading, spacing: 5) { Text(show(f.value)).font(.caption.weight(.bold)).foregroundStyle(Ink.main) } }
            if let n = near {
                RuleMark(x: .value("", Double(n.day.n))).lineStyle(.init(lineWidth: 1.2)).foregroundStyle(Ink.main.opacity(0.5))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) { HStack(spacing: 6) { Text(pickText(n.day)).opacity(0.75); Text(show(n.value)).fontWeight(.bold) }.font(.footnote.weight(.medium)).foregroundStyle(Ink.page).padding(.horizontal, 11).frame(height: 32).background(Ink.main, in: .rect(cornerRadius: 11)) }
                PointMark(x: .value("", Double(n.day.n)), y: .value("", n.value)).symbolSize(110).foregroundStyle(tone.mark)
            }
        }
        .chartYScale(domain: lo...hi)
        .chartXScale(domain: Double(first)...Double(last), range: .plotDimension(startPadding: 6, endPadding: 16))
        .chartXSelection(value: $picked)
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { v in AxisGridLine().foregroundStyle(Ink.grid); AxisValueLabel { if let x = v.as(Double.self) { Text(axis(x)).font(.caption.weight(.medium)).foregroundStyle(Ink.axis) } } } }
        .chartXAxis { AxisMarks(values: ticks.map { Double($0.n) }) { v in AxisValueLabel(anchor: .topLeading) { if let n = v.as(Double.self) { Text(tick(Day(Int(n)))).font(.caption.weight(.medium)).foregroundStyle(Ink.axis).fixedSize() } } } }
        .frame(height: height).drawnText()
        .accessibilityLabel("Line from \(points.first.map { show($0.value) } ?? "") to \(points.last.map { show($0.value) } ?? "")")
    }
    private var span: Int { (points.last?.day.n ?? 0) - (points.first?.day.n ?? 0) }
    private var ticks: [Day] {
        guard let a = points.first?.day, let b = points.last?.day, b > a else { return [] }
        if span <= 45 { return stride(from: a.n, to: b.n - 2, by: max(1, span / 4)).map(Day.init) }
        var o: [Day] = [], d = a.monthStart < a ? a.nextMonthStart : a
        while d <= b - 8 { o.append(d); d = d.nextMonthStart }
        let k = max(1, Int((Double(o.count) / 6).rounded(.up)))
        return o.enumerated().filter { $0.offset % k == 0 }.map(\.element)
    }
    private func tick(_ d: Day) -> String { span <= 45 ? words.date(d) : String(Words.months[d.month - 1].prefix(3)) }
}

/// Blood pressure: each reading is a bar from the lower to the upper number.
struct PressureBars: View {
    let readings: [Pressure], words: Words, cal: Calendar
    var body: some View {
        let r = Array(readings.suffix(16)), lo: Double = min(60, r.map(\.lower).min() ?? 60) - 6, hi: Double = max(140, r.map(\.upper).max() ?? 140) + 8
        Chart {
            ForEach(Array(r.enumerated()), id: \.offset) { i, p in
                BarMark(x: .value("", i), yStart: .value("Lower", p.lower), yEnd: .value("Upper", p.upper), width: .fixed(11)).cornerRadius(5.5).foregroundStyle(LinearGradient(colors: [.white, Color(hex: 0xFF9FB2)], startPoint: .top, endPoint: .bottom))
                if i == r.count - 1 {
                    PointMark(x: .value("", i), y: .value("", p.upper)).opacity(0).annotation(position: .top, spacing: 2) { Text(words.number(p.upper)).font(.footnote.weight(.bold)).foregroundStyle(.white) }
                    PointMark(x: .value("", i), y: .value("", p.lower)).opacity(0).annotation(position: .bottom, spacing: 2) { Text(words.number(p.lower)).font(.footnote.weight(.bold)).foregroundStyle(.white) }
                }
            }
        }
        .chartYScale(domain: lo...hi)
        .chartXScale(domain: -0.7...(Double(max(r.count, 2)) - 0.3))
        .chartXAxis { AxisMarks(values: r.count < 5 ? [0, r.count - 1] : [0, r.count / 2, r.count - 1]) { v in AxisValueLabel(anchor: edge(v.index, of: r.count < 5 ? 2 : 3), collisionResolution: .disabled) { if let i = v.as(Int.self), r.indices.contains(i) { Text(words.date(Day(r[i].at, cal))).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
        .chartYAxis { AxisMarks(position: .trailing, values: [60, 80, 100, 120, 140]) { v in AxisGridLine().foregroundStyle(.white.opacity(0.17)); AxisValueLabel().font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } }
        .frame(height: 230).drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Your last \(r.count) blood pressure readings")
    }
}

// MARK: Energy and stress

struct EnergyCurve: View {
    let day: EnergyDay, words: Words
    var tone: Tone = .energy
    var workouts: [(Int, String)] = []
    var small = false
    var body: some View {
        let ink = small ? Ink.main : tone.ink, axis = small ? Ink.axis : tone.ink.opacity(0.8), a = day.points.first?.minute ?? 420, b = day.points.last?.minute ?? 1380
        let level = LinearGradient(colors: [Ink.good, Ink.mid, Ink.low], startPoint: .top, endPoint: .bottom)
        Chart {
            ForEach(day.points) { p in
                AreaMark(x: .value("Time", p.minute), yStart: .value("", 0), yEnd: .value("Energy", p.value)).interpolationMethod(.monotone)
                    .foregroundStyle(small ? AnyShapeStyle(LinearGradient(colors: [Ink.good.opacity(0.42), Ink.mid.opacity(0.28), Ink.low.opacity(0.06)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(LinearGradient(colors: [Color(0xFFFFFF, 0xFFD36B).opacity(0.85), Color(0xFFFFFF, 0xFFD36B).opacity(0.08)], startPoint: .top, endPoint: .bottom)))
            }
            ForEach(day.points.filter { $0.past || !small }) { p in
                LineMark(x: .value("Time", p.minute), y: .value("Energy", p.value), series: .value("", "past")).interpolationMethod(.monotone).lineStyle(.init(lineWidth: small ? 3.2 : 4, lineCap: .round)).foregroundStyle(small ? AnyShapeStyle(level) : AnyShapeStyle(Color(0x231500, 0xFFE3A3)))
            }
            if small { ForEach(day.points.filter { !$0.past || $0.minute == day.now?.minute }) { p in LineMark(x: .value("Time", p.minute), y: .value("Energy", p.value), series: .value("", "next")).interpolationMethod(.monotone).lineStyle(.init(lineWidth: 3.2, lineCap: .round, dash: [0.1, 7])).foregroundStyle(level) } }
            if let n = day.now, small { dot(n, ink, Ink.card); PointMark(x: .value("", n.minute), y: .value("", n.value)).opacity(0).annotation(position: .bottomTrailing, spacing: 3) { label("Now") } }
            if !small {
                dot(day.best, Color(hex: 0x18B982), ink)
                PointMark(x: .value("", day.best.minute), y: .value("", day.best.value)).opacity(0).annotation(position: .trailing, spacing: 14) { label("Best, \(words.hour(words.roundHour(day.best.minute)))") }
            }
            if let d = day.dip {
                if !small { dot(d, Ink.low, ink) }
                PointMark(x: .value("", d.minute), y: .value("", d.value)).opacity(0).annotation(position: .bottom, spacing: small ? 6 : 12) { label(small ? "Often dips, \(words.hour(words.roundHour(d.minute)))" : "Afternoon dip, \(words.hour(words.roundHour(d.minute)))") }
            }
            if !small { ForEach(workouts, id: \.0) { m, t in if let p = day.points.min(by: { abs($0.minute - m) < abs($1.minute - m) }) {
                PointMark(x: .value("", p.minute), y: .value("", p.value)).opacity(0).annotation(position: .top, spacing: 12) { Label(t, systemImage: "figure.run").font(.caption.weight(.semibold)).foregroundStyle(tone.darkInk ? Color(0xFFFFFF, 0x231500) : .black).padding(.horizontal, 9).frame(height: 24).background(ink, in: .capsule).fixedSize() }
            } } }
        }
        .chartXScale(domain: a...b).chartYScale(domain: 0...104)
        .chartXAxis { AxisMarks(values: Array(stride(from: (a / 240 + 1) * 240, to: b - 30, by: 240))) { v in AxisValueLabel { if let m = v.as(Int.self) { Text(words.hour(Double(m))).font(.caption.weight(.medium)).foregroundStyle(axis) } } } }
        .chartYAxis { AxisMarks(position: .trailing, values: [0, 50, 100]) { v in if !small { AxisGridLine().foregroundStyle(ink.opacity(0.14)); AxisValueLabel { Text(["Low", "Mid", "High"][v.index]).font(.caption.weight(.medium)).foregroundStyle(axis) } } } }
        .frame(height: small ? 124 : 260)
        .drawnText().accessibilityElement(children: .ignore)
        .accessibilityLabel("Estimated energy. Best around \(words.hour(words.roundHour(day.best.minute)))." + (day.dip.map { " Dips around \(words.hour(words.roundHour($0.minute)))." } ?? "") + " Lower toward bedtime.")
    }
    private func label(_ s: String) -> some View { Text(s).font(small ? .caption.weight(.semibold) : .subheadline.weight(.bold)).foregroundStyle(small ? Ink.main : tone.ink).fixedSize() }
    @ChartContentBuilder private func dot(_ p: EnergyPoint, _ fill: Color, _ ring: Color) -> some ChartContent {
        PointMark(x: .value("", p.minute), y: .value("", p.value)).symbolSize(small ? 150 : 190).foregroundStyle(ring)
        PointMark(x: .value("", p.minute), y: .value("", p.value)).symbolSize(small ? 72 : 90).foregroundStyle(fill)
    }
}

/// Typical stress for each weekday and time of day.
struct StressGrid: View {
    let cells: [StressModel.Cell], words: Words
    var body: some View {
        let top = cells.compactMap { $0.level == nil ? nil : $0 }.max { $0.level! < $1.level! }
        VStack(alignment: .leading, spacing: 8) {
            Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                ForEach(1...7, id: \.self) { d in
                    GridRow {
                        Text(Words.weekdays[d - 1].prefix(3)).font(.footnote.weight(.medium)).foregroundStyle(Ink.sub).frame(width: 34, alignment: .leading).drawnText()
                        ForEach(0..<8, id: \.self) { b in
                            let c = cells.first { $0.weekday == d && $0.block == b }
                            Group {
                                if let l = c?.level { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Ink.calmColor((l - 1.8) / 6.3)) } else { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Ink.axis.opacity(0.5), style: .init(lineWidth: 1.2, dash: [3, 3])) }
                            }
                            .frame(height: 25)
                            .overlay { if c != nil, c?.id == top?.id { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Ink.main, lineWidth: 2).padding(-2.5) } }
                        }
                    }
                }
                GridRow { Color.clear.frame(width: 34, height: 1); ForEach(0..<8, id: \.self) { b in Text(b % 2 == 0 ? words.hour(Double(360 + b * 120)) : "").font(.caption.weight(.medium)).foregroundStyle(Ink.axis).fixedSize().frame(maxWidth: .infinity, alignment: .leading) } }
            }
            HStack(spacing: 7) {
                Text("Calm"); Capsule().fill(LinearGradient(colors: Ink.calm, startPoint: .leading, endPoint: .trailing)).frame(width: 100, height: 9); Text("Tense"); Spacer()
                RoundedRectangle(cornerRadius: 4).strokeBorder(Ink.axis, style: .init(lineWidth: 1.2, dash: [3, 3])).frame(width: 17, height: 12); Text("No reading")
            }.font(.caption.weight(.medium)).foregroundStyle(Ink.sub).padding(.leading, 38)
        }.dynamicTypeSize(...DynamicTypeSize.xLarge)
        .drawnText().accessibilityElement(children: .ignore).accessibilityLabel(words.stressTitle(cells))
    }
}

/// One day of stress: colored where the body was still, empty where it wasn't seen.
struct StressDay: View {
    let states: [StressState], words: Words
    var body: some View {
        VStack(spacing: 6) {
            Canvas { c, z in
                let w = z.width / 96, base = z.height
                for q in 0..<96 {
                    let s = Array(states[(q * 3)..<(q * 3 + 3)]), v = s.compactMap { if case .level(let x) = $0 { x } else { nil } }, x = CGFloat(q) * w
                    if !v.isEmpty {
                        let l = v.reduce(0, +) / Double(v.count), h = max(6, base * CGFloat(l / 10))
                        c.fill(Path(roundedRect: .init(x: x + 0.5, y: base - h, width: max(1, w - 1), height: h), cornerRadius: w / 2), with: .color(l < 3.5 ? Color(0x231500, 0xFFE3A3).opacity(0.38) : l < 6 ? Color(0xE8650A, 0xFFA23E) : Color(0xC21733, 0xFF4F62)))
                    } else if s.contains(.moving) { c.fill(Path(roundedRect: .init(x: x + 0.5, y: base - 5, width: max(1, w - 1), height: 5), cornerRadius: 2), with: .color(Color(0x0D6D3C, 0x35BE6D))) }
                    else if s.contains(.asleep) { c.fill(Path(roundedRect: .init(x: x + 0.5, y: base - 5, width: max(1, w - 1), height: 5), cornerRadius: 2), with: .color(Color(0x2A4FC4, 0x7DB1FF))) }
                }
            }.frame(height: 170)
            HStack { ForEach([0, 6, 12, 18], id: \.self) { h in Text(words.hour(Double(h * 60))).frame(maxWidth: .infinity, alignment: .leading) } }.font(.caption.weight(.medium)).opacity(0.8)
        }.accessibilityHidden(true)
    }
}

/// What the person said next to what the watch saw.
struct FeltAndSeen: View {
    struct D: Identifiable { var day: Day, felt: Double, seen: Double; var id: Day { day } }
    let days: [D], words: Words
    var body: some View {
        let gap = days.max { abs($0.felt - $0.seen) < abs($1.felt - $1.seen) }
        Chart {
            ForEach(days) { d in
                let n = -Double(days.firstIndex { $0.day == d.day } ?? 0)
                RuleMark(xStart: .value("", min(d.felt, d.seen)), xEnd: .value("", max(d.felt, d.seen)), y: .value("Day", n)).lineStyle(.init(lineWidth: 7, lineCap: .round)).foregroundStyle(LinearGradient(colors: d.felt > d.seen ? [Ink.low.opacity(0.4), Ink.said.opacity(0.4)] : [Ink.said.opacity(0.4), Ink.low.opacity(0.4)], startPoint: .leading, endPoint: .trailing))
                PointMark(x: .value("Watch", d.seen), y: .value("Day", n)).symbolSize(150).foregroundStyle(Ink.low)
                PointMark(x: .value("You", d.felt), y: .value("Day", n)).symbol(.diamond).symbolSize(120).foregroundStyle(Ink.said)
            }
        }
        .chartXScale(domain: 0.0...10.0, range: .plotDimension(startPadding: 10, endPadding: 10))
        .chartXAxis { AxisMarks(values: [0.0, 5.0, 10.0]) { v in AxisGridLine().foregroundStyle(Ink.grid); AxisValueLabel(anchor: v.index == 0 ? .topLeading : v.index == 2 ? .topTrailing : .top) { Text(["Calm", "Medium", "Very tense"][v.index]).font(.caption.weight(.medium)).foregroundStyle(Ink.axis).fixedSize() } } }
        .chartYScale(domain: rows(days.count))
        .chartYAxis { AxisMarks(position: .leading, values: days.indices.map { -Double($0) }) { v in AxisValueLabel { if days.indices.contains(v.index) { RowName(day: days[v.index].day, on: days[v.index].day == gap?.day, words: words) } } } }
        .frame(height: CGFloat(days.count) * 28 + 28)
        .drawnText().accessibilityElement(children: .ignore).accessibilityLabel(days.map { "\(words.weekday($0.day)): you said \(words.level($0.felt).lowercased()), your watch showed \(words.level($0.seen).lowercased())" }.joined(separator: ". "))
    }
}
