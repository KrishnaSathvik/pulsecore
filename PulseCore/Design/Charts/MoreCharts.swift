import SwiftUI
import Charts
import PulseEngine

// MARK: Training

struct EffortWeek: View {
    struct D: Identifiable { var day: Day, effort: [Double]; var id: Day { day }; var total: Double { effort.reduce(0, +) } }
    let days: [D], today: Day, words: Words
    var body: some View {
        let top = max(60, days.map(\.total).max() ?? 60)
        VStack(alignment: .leading, spacing: 16) {
            Chart {
                ForEach(days) { d in
                    ForEach(Array(d.effort.enumerated()), id: \.offset) { i, m in
                        if m > 0 { BarMark(x: .value("Day", words.shortWeekday(d.day)), y: .value(Effort(rawValue: i)!.name, m), width: .fixed(34)).cornerRadius(7).foregroundStyle(LinearGradient(colors: [Ink.effort[i].0, Ink.effort[i].1], startPoint: .top, endPoint: .bottom)) }
                    }
                    PointMark(x: .value("Day", words.shortWeekday(d.day)), y: .value("", d.total)).opacity(0).annotation(position: .top, spacing: d.total > 0 ? 3 : 0) {
                        Text(d.total > 0 ? "\(Int(d.total.rounded()))" : d.day == today ? "Today" : "Rest").font(d.total > 0 ? .subheadline.weight(.bold) : .caption.weight(.semibold)).foregroundStyle(.white.opacity(d.total > 0 ? 1 : 0.85)).fixedSize()
                    }
                }
            }
            .chartYScale(domain: 0...(top * 1.14))
            .chartXAxis { AxisMarks { v in AxisValueLabel { if let s = v.as(String.self) { Text(s).font(.caption.weight(s == words.shortWeekday(today) ? .bold : .medium)).foregroundStyle(.white.opacity(s == words.shortWeekday(today) ? 1 : 0.86)) } } } }
            .chartYAxis { AxisMarks(position: .trailing, values: top > 100 ? [0, 60, 120] : [0, 30, 60]) { v in AxisGridLine().foregroundStyle(.white.opacity(0.17)); AxisValueLabel { if let x = v.as(Int.self) { Text(x == 0 ? "0" : "\(x) min").font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
            .frame(height: 222)
            .drawnText().accessibilityElement(children: .ignore).accessibilityLabel(days.map { "\(words.weekday($0.day)): \($0.total > 0 ? "\(Int($0.total.rounded())) minutes" : "rest")" }.joined(separator: ". "))
            EffortKey(effort: (0..<4).map { i in days.reduce(0) { $0 + $1.effort[i] } }, onField: true)
        }
    }
}
struct EffortKey: View {
    let effort: [Double]
    var onField = false
    var body: some View {
        FlowLayout(spacing: 16, line: 10) {
            ForEach(Effort.allCases, id: \.self) { e in
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) { Circle().fill(onField ? Ink.effort[e.rawValue].1 : Ink.effortCard[e.rawValue]).frame(width: 10, height: 10); Text(e.name).font(.footnote.weight(.medium)).foregroundStyle(onField ? AnyShapeStyle(.white.opacity(0.88)) : AnyShapeStyle(Ink.sub)) }
                    Text("\(Int(effort[e.rawValue].rounded())) min").font(.headline).foregroundStyle(onField ? .white : Ink.main)
                }.frame(minWidth: 68, alignment: .leading).accessibilityElement(children: .combine)
            }
        }
    }
}

/// Sixteen weeks of active days.
struct ActiveCalendar: View {
    let minutes: [Day: Double], today: Day, words: Words
    var weeks = 16
    var body: some View {
        let first = today.weekStart - (weeks - 1) * 7
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                let gap: CGFloat = 2.6, left: CGFloat = 32, w = (g.size.width - left) / CGFloat(weeks) - gap
                ZStack(alignment: .topLeading) {
                    ForEach(0..<weeks, id: \.self) { k in let d = first + k * 7
                        if d.ymd.day <= 7, k < weeks - 1 { Text(Words.months[d.month - 1].prefix(3)).font(.caption.weight(.medium)).foregroundStyle(Ink.axis).fixedSize().offset(x: left + CGFloat(k) * (w + gap), y: 0) } }
                    ForEach([0, 2, 4, 6], id: \.self) { i in Text(Words.weekdays[i].prefix(3)).font(.caption2.weight(.medium)).foregroundStyle(Ink.axis).offset(x: 0, y: 19 + CGFloat(i) * 19.4 + 1) }
                    ForEach(0..<(weeks * 7), id: \.self) { i in
                        let d = first + i, m = minutes[d] ?? 0
                        if d <= today {
                            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Ink.greens[m < 10 ? 0 : m < 30 ? 1 : m < 50 ? 2 : 3]).frame(width: w, height: 17)
                                .overlay { if d == today { RoundedRectangle(cornerRadius: 6.5, style: .continuous).strokeBorder(Ink.main, lineWidth: 1.8).padding(-1.5) } }
                                .offset(x: left + CGFloat(i / 7) * (w + gap), y: 18 + CGFloat(i % 7) * 19.4)
                        }
                    }
                }
            }.frame(height: 156)
            HStack(spacing: 10) { Text("Minutes active").foregroundStyle(Ink.axis); ForEach(Array(["Rest", "10+", "30+", "50+"].enumerated()), id: \.offset) { i, t in HStack(spacing: 4) { RoundedRectangle(cornerRadius: 4).fill(Ink.greens[i]).frame(width: 13, height: 13); Text(t).foregroundStyle(Ink.sub) } } }.font(.caption2.weight(.medium)).padding(.leading, 32)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Active days over the last \(weeks) weeks. \(minutes.filter { $0.key >= first && $0.value >= 10 }.count) days with 10 minutes or more.")
    }
}

/// Pace above, heart rate below, over the same distance.
struct PaceAndHeart: View {
    let workout: Workout, words: Words
    var body: some View {
        let n = min(workout.pace.count, workout.heart.count), per = workout.minutes / Double(max(1, n))
        let dist = workout.pace.prefix(n).reduce(into: [0.0]) { $0.append($0.last! + ($1 > 0 ? per / $1 : 0)) }.dropFirst().map { words.distanceValue($0) }
        let pace = workout.pace.prefix(n).map { $0 * words.unitKm }, ok = pace.filter { $0 > 0 }, mid = Stats.median(ok), lo = min(ok.min() ?? 0, mid - 0.75) - 0.05, hi = max(ok.max() ?? 1, mid + 0.75) + 0.05
        let end = dist.last ?? 1, top = Int(workout.topHeart ?? 0)
        VStack(alignment: .leading, spacing: 4) {
            Text(words.metric ? "Minutes per km" : "Minutes per mile").font(.caption.weight(.semibold)).foregroundStyle(Ink.main)
            Chart {
                ForEach(0..<n, id: \.self) { i in if pace[i] > 0 { LineMark(x: .value("", dist[i]), y: .value("Pace", -pace[i])).interpolationMethod(.monotone).lineStyle(.init(lineWidth: 3.5, lineCap: .round)).foregroundStyle(LinearGradient(colors: [Tone.pattern.soft, Tone.movement.mark], startPoint: .leading, endPoint: .trailing)) } }
                RuleMark(y: .value("", -hi)).opacity(0).annotation(position: .overlay) { Text("Mostly near \(words.pace(mid / words.unitKm))").font(.caption.weight(.semibold)).foregroundStyle(Ink.main) }
            }
            .chartYScale(domain: -hi - 0.12 ... -lo).chartXScale(domain: 0...end).chartXAxis(.hidden)
            .chartYAxis { AxisMarks(position: .trailing, values: [-(mid - 0.5), -mid, -(mid + 0.5)]) { v in AxisGridLine().foregroundStyle(Ink.grid); AxisValueLabel { if let x = v.as(Double.self) { Text(words.pace(-x / words.unitKm)).font(.caption.weight(.medium)).foregroundStyle(Ink.axis).lineLimit(1).minimumScaleFactor(0.7).frame(width: 38, alignment: .trailing) } } } }
            .frame(height: 96)
            Text("Beats a minute").font(.caption.weight(.semibold)).foregroundStyle(Ink.main).padding(.top, 6)
            HeartLine(x: dist, heart: Array(workout.heart.prefix(n)), end: end, top: top) { $0 == 0 ? "Start" : words.number($0) + " " + (words.metric ? "km" : $0 == 1 ? "mile" : "miles") }
        }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Pace stayed near \(words.pace(mid / words.unitKm)) a \(words.distanceUnit). Heart rate rose to \(top).")
    }
}
struct HeartLine: View {
    let x: [Double], heart: [Double], end: Double, top: Int
    var height: CGFloat = 128
    let tick: (Double) -> String
    var body: some View {
        let h = heart.filter { $0 > 0 }, lo = ((h.min() ?? 90) / 10).rounded(.down) * 10 - 5, hi = ((h.max() ?? 150) / 10).rounded(.up) * 10 + 6, step = end > 24 ? 10.0 : end > 12 ? 5 : end > 5 ? 2 : 1
        Chart {
            ForEach(Array(zip(x, heart).enumerated()), id: \.offset) { _, p in if p.1 > 0 {
                AreaMark(x: .value("", p.0), yStart: .value("", lo), yEnd: .value("", p.1)).interpolationMethod(.monotone).foregroundStyle(LinearGradient(colors: [Tone.heart.mark.opacity(0.32), Tone.heart.mark.opacity(0)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("", p.0), y: .value("", p.1)).interpolationMethod(.monotone).lineStyle(.init(lineWidth: 3.5, lineCap: .round)).foregroundStyle(LinearGradient(colors: [Tone.heart.soft, Tone.heart.mark], startPoint: .leading, endPoint: .trailing))
            } }
            if let i = heart.indices.max(by: { heart[$0] < heart[$1] }), x.indices.contains(i) { PointMark(x: .value("", x[i]), y: .value("", heart[i])).symbolSize(80).foregroundStyle(Tone.heart.mark).annotation(position: x[i] > end * 0.8 ? .topLeading : .top, spacing: 3) { Text("\(top)").font(.footnote.weight(.bold)).foregroundStyle(Ink.main) } }
        }
        .chartYScale(domain: lo...hi).chartXScale(domain: 0...max(end, 0.1))
        .chartXAxis { AxisMarks(values: Array(stride(from: 0, to: end * 0.97, by: step))) { v in AxisValueLabel(anchor: v.index == 0 ? .topLeading : .top) { if let d = v.as(Double.self) { Text(tick(d)).font(.caption.weight(.medium)).foregroundStyle(Ink.axis).fixedSize() } } } }
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in AxisGridLine().foregroundStyle(Ink.grid); AxisValueLabel { if let b = v.as(Int.self) { Text("\(b)").font(.caption.weight(.medium)).foregroundStyle(Ink.axis).frame(width: 38, alignment: .trailing) } } } }
        .frame(height: height).drawnText()
    }
}

/// Each kilometer or mile as a bar. Longer is slower.
struct SplitBars: View {
    let splits: [Training.Split], words: Words
    var body: some View {
        let slow = splits.map(\.minutes).max() ?? 1, fast = splits.filter { $0.part >= 0.99 }.min { $0.minutes < $1.minutes }
        VStack(spacing: 8) {
            ForEach(splits) { s in
                HStack(spacing: 10) {
                    Text(s.part >= 0.99 ? "\(s.n)" : words.number(Double(s.n - 1) + s.part, 1)).font(.subheadline.weight(.semibold)).foregroundStyle(Ink.sub).frame(width: 30, alignment: .leading).drawnText()
                    GeometryReader { g in
                        Capsule().fill(LinearGradient(colors: s.n == fast?.n ? [Tone.training.mark, Color(0x137A3A, 0x7DF09A)] : [Tone.training.soft.opacity(0.55), Tone.training.mark.opacity(0.65)], startPoint: .leading, endPoint: .trailing)).frame(width: g.size.width * CGFloat(0.45 + 0.55 * s.minutes / slow))
                    }.frame(height: 24)
                    Text(words.pace(s.minutes / words.unitKm)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.7).frame(width: 46, alignment: .trailing)
                    if let h = s.heart { Text("\(Int(h.rounded()))").font(.subheadline).monospacedDigit().foregroundStyle(Ink.sub).lineLimit(1).minimumScaleFactor(0.7).frame(width: 34, alignment: .trailing) }
                }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel("\(words.distanceUnit) \(s.n), \(words.pace(s.minutes / words.unitKm))" + (s.heart.map { ", heart rate \(Int($0))" } ?? ""))
            }
        }
    }
}

/// Lifts over time as steps, with the best ones marked.
struct LiftSteps: View {
    let points: [Strength.Point], words: Words, cal: Calendar
    var body: some View {
        let p = points.filter { $0.best != nil }, v = p.map { words.weightValue($0.best!) }, lo = (v.min() ?? 0) * 0.94, hi = (v.max() ?? 1) * 1.05
        var best = 0.0
        let marks = p.enumerated().compactMap { i, x -> Int? in if x.best! > best * 1.004 { best = x.best!; return i }; return nil }
        return Chart {
            ForEach(Array(p.enumerated()), id: \.offset) { i, x in
                AreaMark(x: .value("", x.at), yStart: .value("", lo), yEnd: .value("", words.weightValue(x.best!))).interpolationMethod(.stepEnd).foregroundStyle(LinearGradient(colors: [.white.opacity(0.30), .white.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("", x.at), y: .value("", words.weightValue(x.best!))).interpolationMethod(.stepEnd).lineStyle(.init(lineWidth: 3)).foregroundStyle(Color(hex: 0xCFF7DC))
                if marks.contains(i) { PointMark(x: .value("", x.at), y: .value("", words.weightValue(x.best!))).symbolSize(i == marks.last ? 130 : 50).foregroundStyle(i == marks.last ? Color(hex: 0xFFC93C) : .white) }
                if i == marks.last { PointMark(x: .value("", x.at), y: .value("", words.weightValue(x.best!))).opacity(0).annotation(position: .topLeading, spacing: 4) { Text("Best so far, \(words.weight(x.best!, places: 0))").font(.footnote.weight(.bold)).foregroundStyle(.white).fixedSize() } }
            }
        }
        .chartYScale(domain: lo...hi)
        .chartXAxis { AxisMarks(values: .stride(by: .month)) { v in AxisValueLabel(format: .dateTime.month(.abbreviated)).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } }
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { v in AxisGridLine().foregroundStyle(.white.opacity(0.17)); AxisValueLabel().font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } }
        .frame(height: 220).drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Estimated single lift, from \(words.number(v.first ?? 0)) to \(words.number(v.last ?? 0)) \(words.weightUnit)")
    }
}

/// How many sets each part of the body got.
struct MuscleBars: View {
    let sets: [Muscle: Int]
    var body: some View {
        let top = Double(max(1, sets.values.max() ?? 1))
        VStack(spacing: 10) {
            ForEach(Muscle.allCases.sorted { (sets[$0] ?? 0) > (sets[$1] ?? 0) }, id: \.self) { m in
                HStack(spacing: 10) {
                    Text(m.rawValue.capitalized).font(.subheadline.weight(.medium)).foregroundStyle(Ink.main).frame(width: 82, alignment: .leading).drawnText()
                    HStack(spacing: 3) { ForEach(0..<max(0, sets[m] ?? 0), id: \.self) { _ in RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Tone.training.mark.gradient).frame(maxWidth: 14) }; Spacer(minLength: 0) }.frame(height: 20)
                    Text("\(sets[m] ?? 0)").font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).frame(width: 28, alignment: .trailing)
                }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel("\(m.rawValue), \(sets[m] ?? 0) sets").opacity(top > 0 ? 1 : 0)
            }
        }
    }
}

// MARK: Patterns

/// Every day as a dot, sorted into with and without.
struct TwoSides: View {
    let pattern: Pattern, sides: (with: String, without: String), words: Words
    private static let green = Color(hex: 0x9CF5B4), blue = Color(hex: 0x9CC9FF)
    var body: some View {
        let amounts = pattern.days.compactMap(\.amount), scatter = amounts.count == pattern.days.count && amounts.count > 10, v = pattern.days.map(\.value), pad = max(0.4, ((v.max() ?? 1) - (v.min() ?? 0)) * 0.1)
        let lo = pattern.outcome.isMinutes ? 0 : (v.min() ?? 0) - pad, hi = (v.max() ?? 1) + pad * 1.6, limit = 30.0, xEnd = scatter ? max(80, (amounts.max() ?? 80).rounded(.up)) : 2.0
        let div = scatter ? limit : 1.0
        VStack(alignment: .leading, spacing: 8) {
            Text(words.outcomeUnit(pattern.outcome) + (pattern.outcome == .fallAsleep ? " to fall asleep that night" : "")).font(.footnote.weight(.medium)).opacity(0.88)
            Chart {
                RectangleMark(xStart: .value("", div), xEnd: .value("", xEnd), yStart: .value("", lo), yEnd: .value("", hi)).foregroundStyle(Self.green.opacity(0.09))
                RuleMark(x: .value("", div)).lineStyle(.init(lineWidth: 1.2, dash: [3, 4])).foregroundStyle(.white.opacity(0.55))
                ForEach(Array(pattern.days.enumerated()), id: \.offset) { i, d in
                    PointMark(x: .value("", scatter ? min(d.amount!, xEnd) : (d.yes ? 1.5 : 0.5) + spread(i)), y: .value("", d.value)).symbolSize(72).foregroundStyle((d.yes ? Self.green : Self.blue).opacity(0.72))
                }
                bar(from: scatter ? 0 : 0.08, to: scatter ? limit - 1.5 : 0.92, at: pattern.withoutMiddle, left: true)
                bar(from: scatter ? limit + 1.5 : 1.08, to: scatter ? xEnd : 1.92, at: pattern.withMiddle, left: false)
            }
            .chartXScale(domain: 0...xEnd).chartYScale(domain: lo...hi)
            .chartXAxis { if scatter { AxisMarks(values: .automatic(desiredCount: 5)) { _ in AxisValueLabel().font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } }
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { v in AxisGridLine().foregroundStyle(.white.opacity(0.15)); AxisValueLabel { if let x = v.as(Double.self) { Text(pattern.outcome == .sleepLength ? "\(Int(x / 60))h" : words.number(x)).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
            .chartOverlay(alignment: .top) { p in
                GeometryReader { g in if let f = p.plotFrame { let r = g[f], x = p.position(forX: div) ?? 0
                    Text(sides.without).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6).frame(width: max(10, x - 6), alignment: .leading).offset(x: r.minX + 6, y: r.minY + 4)
                    Text(sides.with).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6).frame(width: max(10, r.width - x - 8), alignment: .leading).offset(x: r.minX + x + 6, y: r.minY + 4)
                } }
            }
            .frame(height: 262)
            if scatter { Text("Minutes walked that day").font(.footnote.weight(.medium)).opacity(0.88).frame(maxWidth: .infinity) }
        }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel("\(sides.with): typically \(words.outcomeValue(pattern.outcome, pattern.withMiddle)). \(sides.without): typically \(words.outcomeValue(pattern.outcome, pattern.withoutMiddle)).")
    }
    private func spread(_ i: Int) -> Double { var r = Seeded(UInt64(i) &+ 3); return (r.unit() - 0.5) * 0.7 }
    @ChartContentBuilder private func bar(from a: Double, to b: Double, at y: Double, left: Bool) -> some ChartContent {
        RuleMark(xStart: .value("", a), xEnd: .value("", b), y: .value("", y)).lineStyle(.init(lineWidth: 5, lineCap: .round)).foregroundStyle(.white)
            .annotation(position: .overlay, alignment: left ? .leading : .trailing) { Text(words.outcomeValue(pattern.outcome, y)).font(.footnote.weight(.bold)).foregroundStyle(Color(hex: 0x063F5E)).padding(.horizontal, 10).frame(height: 26).background(.white, in: .capsule).fixedSize() }
    }
}
extension Outcome { var isMinutes: Bool { [.fallAsleep, .awake].contains(self) } }

/// The same nights counted into groups, with on the left and without on the right.
struct MirrorBars: View {
    struct B: Identifiable { var name: String, with: Int, without: Int; var id: String { name } }
    let bins: [B], withCount: Int, withoutCount: Int, sides: (with: String, without: String)
    var body: some View {
        let top = CGFloat(max(1, bins.map { max($0.with, $0.without) }.max() ?? 1))
        VStack(spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .trailing) { Text(sides.with).font(.footnote.weight(.semibold)).foregroundStyle(Ink.main).multilineTextAlignment(.trailing); Text("\(withCount) days").font(.caption).foregroundStyle(Ink.sub) }.frame(maxWidth: .infinity, alignment: .trailing)
                Color.clear.frame(width: 96, height: 1)
                VStack(alignment: .leading) { Text(sides.without).font(.footnote.weight(.semibold)).foregroundStyle(Ink.main); Text("\(withoutCount) days").font(.caption).foregroundStyle(Ink.sub) }.frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(bins) { b in
                HStack(spacing: 0) {
                    side(b.with, top, [Tone.training.soft, Color(0x17A561, 0x35C776)], left: true)
                    Text(b.name).font(.footnote.weight(.medium)).foregroundStyle(Ink.sub).multilineTextAlignment(.center).frame(width: 96)
                    side(b.without, top, [Color(0x3D7BF2, 0x5B93FA), Color(0x8FB8FF, 0xA9C8FF)], left: false)
                }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel("\(b.name): \(b.with) days with, \(b.without) without")
            }
        }
    }
    private func side(_ n: Int, _ top: CGFloat, _ c: [Color], left: Bool) -> some View {
        GeometryReader { g in
            HStack(spacing: 6) {
                if left { Spacer(minLength: 0); Text("\(n)").font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).fixedSize() }
                if n > 0 { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(LinearGradient(colors: c, startPoint: .leading, endPoint: .trailing)).frame(width: max(6, (g.size.width - 42) * CGFloat(n) / top)) }
                if !left { Text("\(n)").font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).fixedSize(); Spacer(minLength: 0) }
            }.frame(maxHeight: .infinity)
        }.frame(height: 26)
    }
}

/// The days of a test: filled means do it, dashed means don't.
struct PlanDots: View {
    let plan: [Bool]
    var done: [Int: Bool] = [:], today: Int?, tone: Tone = .training
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 12) {
            ForEach(Array(plan.enumerated()), id: \.offset) { i, p in
                ZStack {
                    if p { Circle().fill(tone.mark) } else { Circle().strokeBorder(Ink.axis, style: .init(lineWidth: 2, dash: [3, 3])) }
                    if let d = done[i] { Image(systemName: d == p ? "checkmark" : "minus").font(.system(size: 12, weight: .heavy)).foregroundStyle(p ? .white : Ink.axis) }
                }.frame(width: 28, height: 28).overlay { if i == today { Circle().strokeBorder(Ink.main, lineWidth: 2).padding(-3.5) } }
            }
        }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel("\(plan.count) days, \(plan.filter { $0 }.count) of them with it")
    }
}

// MARK: Body

/// Each weight as a faint dot, the weekly average as the line that matters.
struct WeightChart: View {
    let raw: [(day: Day, value: Double)], smooth: [(day: Day, value: Double)], words: Words, goal: Double?
    var body: some View {
        let v = (raw + smooth).map { words.weightValue($0.value) } + (goal.map { [words.weightValue($0)] } ?? []), lo = (v.min() ?? 0) - 1, hi = (v.max() ?? 1) + 1.2, a = raw.first?.day ?? Day(0), b = raw.last?.day ?? Day(1)
        Chart {
            ForEach(Array(raw.enumerated()), id: \.offset) { _, p in PointMark(x: .value("", p.day.n), y: .value("", words.weightValue(p.value))).symbolSize(20).foregroundStyle(.white.opacity(0.36)) }
            ForEach(Array(smooth.enumerated()), id: \.offset) { _, p in LineMark(x: .value("", p.day.n), y: .value("", words.weightValue(p.value))).interpolationMethod(.monotone).lineStyle(.init(lineWidth: 4, lineCap: .round)).foregroundStyle(.white) }
            if let l = smooth.last { PointMark(x: .value("", l.day.n), y: .value("", words.weightValue(l.value))).symbolSize(130).foregroundStyle(.white) }
            if let g = goal { RuleMark(y: .value("", words.weightValue(g))).lineStyle(.init(lineWidth: 1.5, dash: [4, 4])).foregroundStyle(.white.opacity(0.7)).annotation(position: .bottom, alignment: .leading) { Text("Your goal").font(.caption.weight(.semibold)).foregroundStyle(.white) } }
        }
        .chartYScale(domain: lo...hi).chartXScale(domain: a.n...max(b.n + 1, a.n + 2), range: .plotDimension(startPadding: 2, endPadding: 12))
        .chartXAxis { AxisMarks(values: ticks(a, b)) { v in AxisValueLabel { if let n = v.as(Int.self) { Text(b - a > 60 ? String(Words.months[Day(n).month - 1].prefix(3)) : words.date(Day(n))).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(.white.opacity(0.17)); AxisValueLabel().font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } }
        .frame(height: 232).drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Weekly average weight, now \(smooth.last.map { words.weight($0.value) } ?? "unknown")")
    }
    private func ticks(_ a: Day, _ b: Day) -> [Int] { if b - a <= 60 { return stride(from: a.n, to: b.n, by: max(1, (b - a) / 4)).map { $0 } }; var o: [Int] = [], d = a.nextMonthStart; while d < b { o.append(d.n); d = d.nextMonthStart }; let k = max(1, o.count / 5); return o.enumerated().filter { $0.offset % k == 0 }.map(\.element) }
}

/// What the day's food was made of, as one split bar.
struct SplitBar: View {
    struct S: Identifiable { var name: String, amount: String, share: Double, color: Color; var id: String { name } }
    let parts: [S]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            GeometryReader { g in HStack(spacing: 3) { ForEach(parts) { p in RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.color).frame(width: max(8, (g.size.width - 6) * p.share)).overlay { if p.share > 0.13 { Text("\(Int((p.share * 100).rounded()))%").font(.subheadline.weight(.bold)).foregroundStyle(.black.opacity(0.78)) } } } } }.frame(height: 62)
            HStack(alignment: .top) { ForEach(parts) { p in VStack(alignment: .leading, spacing: 1) { HStack(spacing: 5) { Circle().fill(p.color).frame(width: 10, height: 10); Text(p.name).font(.footnote.weight(.medium)).opacity(0.88) }; Text(p.amount).font(.headline) }.frame(maxWidth: .infinity, alignment: .leading) } }
        }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel(parts.map { "\($0.name) \($0.amount)" }.joined(separator: ", "))
    }
}

/// One bar a day with the person's usual as a band behind.
struct DayBars: View {
    struct B: Identifiable { var day: Day, value: Double?; var id: Day { day } }
    let bars: [B], tone: Tone, words: Words, low: Double?, high: Double?
    var onField = false, today: Day
    let show: (Double) -> String
    var body: some View {
        let ink: Color = onField ? tone.ink : Ink.main, soft: Color = onField ? ink : tone.mark
        let v: [Double] = bars.compactMap(\.value), most: Double = v.max() ?? 0, top: Double = max(most, high ?? 0, 1) * 1.16
        let best: Day? = bars.first { $0.value == most }?.day
        let many: Bool = bars.count > 8, wide: MarkDimension = .fixed(bars.count > 10 ? 6.5 : 26)
        let first: Int = bars.first?.day.n ?? 0, last: Int = bars.last?.day.n ?? 1
        let ticks: [Int] = many ? Array(stride(from: first, through: last, by: 7)) : bars.map(\.day.n)
        let spoken: String = bars.compactMap { b in b.value.map { "\(words.weekday(b.day)) \(show($0))" } }.joined(separator: ", ")
        Chart {
            if let l = low, let h = high { RectangleMark(yStart: .value("", l), yEnd: .value("", h)).foregroundStyle(soft.opacity(0.15)).cornerRadius(6) }
            ForEach(bars) { b in
                BarMark(x: .value("", b.day.n), y: .value("", b.value ?? 0), width: wide).cornerRadius(many ? 3 : 8)
                    .foregroundStyle(fill(b))
                    .annotation(position: .top, spacing: 3) { if !many || b.day == best, let v = b.value { Text(show(v)).font(.caption.weight(.bold)).foregroundStyle(ink).fixedSize() } }
            }
        }
        .chartYScale(domain: 0...top).chartYAxis(.hidden)
        .chartXScale(domain: (Double(first) - 0.5)...(Double(last) + 0.5))
        .chartXAxis { AxisMarks(values: ticks) { v in AxisValueLabel(anchor: .top, horizontalSpacing: 0) { if let n = v.as(Int.self) { name(n, many) } } } }
        .frame(height: 170).drawnText().accessibilityElement(children: .ignore).accessibilityLabel(spoken)
    }
    private func name(_ n: Int, _ many: Bool) -> some View {
        Text(many ? words.date(Day(n)) : words.shortWeekday(Day(n))).font(.caption.weight(.medium)).foregroundStyle(onField ? tone.ink.opacity(0.86) : Ink.axis).fixedSize().frame(width: 1)
    }
    private func fill(_ b: B) -> AnyShapeStyle {
        onField ? AnyShapeStyle(tone.ink.opacity(b.day == today ? 0.55 : 0.95)) : AnyShapeStyle(LinearGradient(colors: [tone.soft, tone.mark], startPoint: .top, endPoint: .bottom))
    }
}

// MARK: Life stages

/// The cycle as a ring of days, with today marked.
struct CycleRing: View {
    let book: CycleBook, today: Day, words: Words
    static let colors: [CycleBook.Phase: Color] = [.period: Color(hex: 0xFF5D8F), .before: Color(hex: 0xFFC4DC), .middle: Color(hex: 0xFFE07A), .after: Color(hex: 0xE59BD0)]
    var body: some View {
        let n = book.dayOfCycle(today) ?? 1, length = max(n, Int((book.usualLength ?? 28).rounded())), start = today - (n - 1), next = book.next(after: today)
        ZStack {
            Canvas { c, z in
                let mid = CGPoint(x: z.width / 2, y: z.height / 2), r = min(z.width, z.height) / 2 - 16
                for i in 0..<length {
                    let a = (Double(i) + 0.5) / Double(length) * 2 * .pi - .pi / 2, p = CGPoint(x: mid.x + r * cos(a), y: mid.y + r * sin(a)), d = start + i
                    let base = Self.colors[book.phase(d) ?? .before]!, s: CGFloat = i == n - 1 ? 13 : 7.5
                    let e = Path(ellipseIn: .init(x: p.x - s, y: p.y - s, width: 2 * s, height: 2 * s))
                    if i == n - 1 { c.fill(e, with: .color(.white)); c.draw(Text("\(n)").font(.system(size: 13, weight: .bold)).foregroundStyle(Color(hex: 0x741044)), at: p) } else { c.fill(e, with: .color(base.opacity(i < n ? 1 : 0.5))) }
                }
            }.frame(height: 270)
            VStack(spacing: 2) {
                Text("Day").font(.subheadline.weight(.semibold)).opacity(0.88)
                Text("\(n)").font(.system(size: 64, weight: .bold)).tracking(-2)
                if let x = next { Text(x.likely > today ? "Period likely in \(words.count(x.likely - today, "day"))" : "Period likely any day").font(.subheadline.weight(.medium)).opacity(0.88).multilineTextAlignment(.center).frame(width: 150) }
            }
        }.frame(maxWidth: .infinity).dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityElement(children: .combine)
    }
}
/// The last cycles as rows, so their length can be compared.
struct CycleRows: View {
    let book: CycleBook, words: Words
    var body: some View {
        let l = Array(book.lengths.suffix(6)), top = CGFloat(max(35, l.map(\.days).max() ?? 35))
        VStack(spacing: 10) {
            ForEach(Array(l.enumerated()), id: \.offset) { _, c in
                let bleed = book.periods.first { $0.start == c.start }?.length ?? 4
                HStack(spacing: 10) {
                    Text(words.date(c.start)).font(.footnote.weight(.medium)).foregroundStyle(Ink.sub).lineLimit(1).minimumScaleFactor(0.7).frame(width: 52, alignment: .leading).drawnText()
                    GeometryReader { g in ZStack(alignment: .leading) {
                        Capsule().fill(Tone.cycle.soft.opacity(0.45)).frame(width: g.size.width * CGFloat(c.days) / top)
                        Capsule().fill(Tone.cycle.mark.gradient).frame(width: g.size.width * CGFloat(bleed) / top)
                    } }.frame(height: 20)
                    Text("\(c.days) days").font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.7).frame(width: 62, alignment: .trailing)
                }.drawnText().accessibilityElement(children: .combine)
            }
        }
    }
}

/// Weeks of pregnancy along a winding path.
struct WeekPath: View {
    let weeks: Int, day: Int
    var body: some View {
        let cols = 10
        VStack(spacing: 7) {
            ForEach(0..<4, id: \.self) { r in
                HStack(spacing: 7) {
                    ForEach(0..<cols, id: \.self) { k in
                        let w = r * cols + k + 1
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.white.opacity(w <= weeks ? 0.92 : 0.18))
                            if w == weeks + 1 { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white, lineWidth: 2) }
                            if w % 10 == 0 { Text("\(w)").font(.system(size: 11, weight: .bold)).foregroundStyle(w <= weeks ? Color(hex: 0x8A2E22) : .white) }
                        }.frame(height: 30)
                    }
                }
            }
        }.drawnText().accessibilityElement(children: .ignore).accessibilityLabel("\(weeks) weeks and \(day) days of 40 weeks")
    }
}

/// Hot flashes by hour of the day and week. Bigger means more.
struct FlashMap: View {
    let flashes: [Menopause.Flash], today: Day, cal: Calendar, words: Words
    var body: some View {
        let weeks = 8, first = today - (weeks * 7 - 1)
        let g = Dictionary(grouping: flashes.filter { Day($0.at, cal) >= first }) { f in (Day(f.at, cal) - first) / 7 * 100 + cal.component(.hour, from: f.at) / 3 }.mapValues(\.count), top = Double(max(2, g.values.max() ?? 2))
        Chart {
            ForEach(Array(g), id: \.key) { k, n in PointMark(x: .value("Week", k / 100), y: .value("Time", k % 100)).symbolSize(620 * Double(n) / top).foregroundStyle((k % 100 < 2 || k % 100 == 7) ? Color(hex: 0x9CC9FF) : Color(hex: 0xFFE07A)) }
        }
        .chartXScale(domain: -0.6...Double(weeks) - 0.4).chartYScale(domain: [8.2, -0.7])
        .chartYAxis { AxisMarks(position: .leading, values: [0, 2, 4, 6]) { v in AxisGridLine().foregroundStyle(.white.opacity(0.17)); AxisValueLabel { if let i = v.as(Int.self) { Text(words.hour(Double(i * 180))).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
        .chartXAxis { AxisMarks(values: [0, 2, 4, 7]) { v in AxisValueLabel { if let i = v.as(Int.self) { Text(i == 7 ? "Now" : words.date(first + i * 7)).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)).fixedSize() } } } }
        .frame(height: 230).drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Hot flashes over eight weeks by time of day")
    }
}

// MARK: Labs

/// One result on the lab's own range.
struct LabBar: View {
    let value: LabValue
    var body: some View {
        let lo = value.low, hi = value.high
        let span: ClosedRange<Double> = {
            if let l = lo, let h = hi { let p = (h - l) * 0.5; return min(l - p, value.value - p * 0.2)...max(h + p, value.value + p * 0.2) }
            if let h = hi { return min(0, value.value)...max(h * 1.6, value.value * 1.1) }
            if let l = lo { return min(l * 0.4, value.value * 0.9)...max(l * 2, value.value * 1.1) }
            return (value.value - 1)...(value.value + 1)
        }()
        GeometryReader { g in
            let x = { (v: Double) in g.size.width * CGFloat((v - span.lowerBound) / max(1e-9, span.upperBound - span.lowerBound)) }, a = lo.map(x) ?? 0, b = hi.map(x) ?? g.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.track).frame(height: 8)
                if value.place != .noRange { Capsule().fill(Ink.good.opacity(0.5)).frame(width: max(8, b - a), height: 8).offset(x: a) }
                Circle().fill(value.place == .above || value.place == .below ? Ink.mid : Ink.main).overlay { Circle().strokeBorder(Ink.card, lineWidth: 2.5) }.frame(width: 17, height: 17).offset(x: min(g.size.width - 17, max(0, x(value.value) - 8.5)))
            }.frame(maxHeight: .infinity)
        }.frame(height: 18).accessibilityHidden(true)
    }
}
/// One result over the years, with the lab's range behind.
struct LabHistory: View {
    let points: [LabPoint], words: Words
    var body: some View {
        let l = points.last?.original.low, h = points.last?.original.high, v = points.map(\.value) + [l, h].compactMap { $0 }, pad = max(((v.max() ?? 1) - (v.min() ?? 0)) * 0.3, 0.1), lo = max(0, (v.min() ?? 0) - pad), hi = (v.max() ?? 1) + pad
        Chart {
            RectangleMark(yStart: .value("", l ?? lo), yEnd: .value("", h ?? hi)).foregroundStyle(Color(hex: 0x7DF0B0).opacity(l == nil && h == nil ? 0 : 0.2))
            ForEach(points) { p in
                LineMark(x: .value("", p.day.n), y: .value("", p.value)).lineStyle(.init(lineWidth: 2.5, dash: [1, 5])).foregroundStyle(.white.opacity(0.7))
                PointMark(x: .value("", p.day.n), y: .value("", p.value)).symbolSize(190).foregroundStyle(.white).annotation(position: .top, spacing: 5) { Text(words.number(p.value, p.value < 10 ? 1 : 0)).font(.headline).foregroundStyle(.white) }
            }
        }
        .chartYScale(domain: lo...hi).chartXScale(domain: ((points.first?.day.n ?? 0) - 40)...((points.last?.day.n ?? 1) + 40))
        .chartXAxis { AxisMarks(values: points.map(\.day.n)) { v in AxisValueLabel(anchor: edge(v.index, of: points.count), collisionResolution: .disabled) { if let n = v.as(Int.self) { Text("\(Words.months[Day(n).month - 1].prefix(3)) \(String(Day(n).year))").font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)).fixedSize() } } } }
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(.white.opacity(0.14)); AxisValueLabel().font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } }
        .frame(height: 236).drawnText().accessibilityElement(children: .ignore).accessibilityLabel(points.map { "\(words.dateYear($0.day)): \(words.number($0.value, 1))" }.joined(separator: ". "))
    }
}

// MARK: Looking back

/// A small line with gaps left open.
struct Spark: View {
    let values: [Double?], tone: Tone
    var body: some View {
        let v = values.compactMap { $0 }, lo = v.min() ?? 0, hi = max(v.max() ?? 1, lo + 0.001)
        Chart {
            ForEach(Array(values.enumerated()), id: \.offset) { i, x in if let x {
                LineMark(x: .value("", i), y: .value("", x)).interpolationMethod(.monotone).lineStyle(.init(lineWidth: 2.6, lineCap: .round)).foregroundStyle(LinearGradient(colors: [tone.soft, tone.mark], startPoint: .leading, endPoint: .trailing))
                if i == values.lastIndex(where: { $0 != nil }) { PointMark(x: .value("", i), y: .value("", x)).symbolSize(46).foregroundStyle(tone.mark) }
            } }
        }.chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(domain: (lo - (hi - lo) * 0.2)...(hi + (hi - lo) * 0.2)).chartXScale(domain: -0.3...(Double(max(1, values.count - 1)) + 0.4)).accessibilityHidden(true)
    }
}
/// Months of the year as petals: longer means more.
struct YearBloom: View {
    let values: [(month: Int, value: Double)], ink: Color
    var body: some View {
        let top = max(values.map(\.value).max() ?? 1, 0.001)
        Canvas { c, z in
            let mid = CGPoint(x: z.width / 2, y: z.height / 2), r0: CGFloat = 34, r1 = min(z.width, z.height) / 2 - 20
            for (i, m) in values.enumerated() {
                let a = Double(i) / Double(max(1, values.count)) * 2 * .pi - .pi / 2, len = r0 + (r1 - r0) * CGFloat(m.value / top)
                var p = Path(); p.move(to: .init(x: mid.x + r0 * cos(a), y: mid.y + r0 * sin(a))); p.addLine(to: .init(x: mid.x + len * cos(a), y: mid.y + len * sin(a)))
                c.stroke(p, with: .linearGradient(.init(colors: [Color(hex: 0x7DF0B0), .white]), startPoint: mid, endPoint: .init(x: mid.x + r1 * cos(a), y: mid.y + r1 * sin(a))), style: .init(lineWidth: 17, lineCap: .round))
                c.draw(Text(Words.months[m.month - 1].prefix(1)).font(.system(size: 12, weight: .bold)).foregroundStyle(ink.opacity(0.9)), at: .init(x: mid.x + (r1 + 14) * cos(a), y: mid.y + (r1 + 14) * sin(a)))
            }
        }.frame(height: 270).accessibilityHidden(true)
    }
}
