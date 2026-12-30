import SwiftUI
import Charts
import PulseEngine

// MARK: Body tab

struct BodyView: View {
    @Environment(\.dynamicTypeSize) private var size
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, t = a.today, w = a.words, follow = m.records.settings.follows
        PlainPage(title: "Body", large: true) {
            let have = m.have, bare = have == .phone || have == .nothing
            Tip(id: "body", text: "Everything about your body, one page each. Tap a tile to open it. You can add more, like weight or lab results, below.")
            if have == .nothing, m.importing == .idle || m.importing == .failed { NoHealthCard() }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: size.isAccessibilitySize ? 1 : 2), spacing: 12) {
                if follow.contains(.sleep) {
                    let x = a.sleep.recent(7, upTo: t)
                    if !bare || !x.isEmpty { Tile(tone: .sleep, icon: "moon.stars.fill", label: "Sleep", value: x.isEmpty ? "None yet" : w.hm(Stats.mean(x.map(\.asleep))), unit: x.isEmpty ? nil : "a night", to: .sleep(t)) { TinyBars(values: days(t - 6, t).map { a.sleep[$0]?.asleep }, ink: .white) } }
                }
                if follow.contains(.heart) {
                    let r = a.data.latest(.restingHeart, upTo: t)
                    if !bare || r != nil { Tile(tone: .heart, icon: "heart.fill", label: "Heart", value: r.map { w.number($0.value) } ?? "None yet", unit: r == nil ? nil : "bpm at rest", to: .heart(t)) { TinyRange(heart: a.data.heart[t - 1]) } }
                }
                if follow.contains(.energy) {
                    let e = a.energy(t)
                    if !bare || e != nil { Tile(tone: .energy, icon: "bolt.fill", label: "Energy", value: e?.now.map { $0.value >= 66 ? "High" : $0.value >= 40 ? "Medium" : "Low" } ?? "Not yet", unit: e?.now == nil ? nil : "now", to: .energy(t)) { TinyCurve(points: e?.points ?? [], now: e?.now) } }
                }
                if follow.contains(.heart), !m.expecting, !bare {
                    let r = a.recovery(t), n: (String, String?) = switch r { case .ready(let x): m.showNumbers ? ("\(x.score)", "today") : (w.recoveryShort(x), nil); case .learning(let k, let of): ("\(k)", "of \(of) nights"); case .onBreak: ("Paused", nil); default: ("Not yet", nil) }
                    Tile(tone: .recovery, icon: "leaf.fill", label: "Recovery", value: n.0, unit: n.1, to: .recovery(t)) { if a.signs(t).isEmpty { Text("How rested your body is").font(.footnote.weight(.medium)).opacity(0.88) } else { TinySigns(signs: a.signs(t)) } }
                }
                if follow.contains(.movement) {
                    let v = a.data.series(.steps, t - 7, t - 1).map(\.value)
                    if have != .nothing || !v.isEmpty { Tile(tone: .movement, icon: "figure.walk", label: "Movement", value: v.isEmpty ? "None yet" : w.number((Stats.mean(v) / 100).rounded() * 100), unit: v.isEmpty ? nil : "steps a day", to: .movement) { TinyBars(values: days(t - 7, t - 1).map { a.data[.steps, $0] }, ink: .white) } }
                }
                if follow.contains(.weight) {
                    let s = BodyMath.smooth(a.data.series(.weight, t - 60, t))
                    Tile(tone: .weight, icon: "scalemass.fill", label: "Weight", value: s.last.map { w.number(w.weightValue($0.value), 1) } ?? "None yet", unit: s.isEmpty ? nil : w.weightUnit, to: .weight) { if s.count > 3 { MiniBand(values: s.map(\.value), low: s.map(\.value).min()!, high: s.map(\.value).max()!).frame(height: 46) } }
                }
                if follow.contains(.food) {
                    let p = a.data.series(.energyIn, t - 7, t - 1).map(\.value)
                    Tile(tone: .food, icon: "fork.knife", label: "Food", value: p.isEmpty ? "None yet" : w.number((Stats.mean(p) / 10).rounded() * 10), unit: p.isEmpty ? nil : "calories", to: .food) { TinyBars(values: days(t - 7, t - 1).map { a.data[.energyIn, $0] }, ink: .white) }
                }
                if follow.contains(.cycle) { Tile(tone: .cycle, icon: "circle.dotted", label: "Cycle", value: a.cycle.dayOfCycle(t).map { "Day \($0)" } ?? "Start", to: .cycle) { TinyDots(day: a.cycle.dayOfCycle(t), of: Int(a.cycle.usualLength ?? 28)) } }
                if follow.contains(.pregnancy) { Tile(tone: .pregnancy, icon: "figure.and.child.holdinghands", label: "Pregnancy", value: m.records.pregnancy?.along(t).map { m.words.count($0.weeks, "week") } ?? m.records.pregnancy?.since(t).map { "Week \($0 / 7 + 1)" } ?? "Start", unit: m.records.pregnancy?.born == nil ? nil : "after birth", to: .pregnancy) { TinyDots(day: m.records.pregnancy?.along(t).map { $0.weeks / 2 }, of: 20) } }
                if follow.contains(.menopause) { let n = m.records.menopause.flashes.filter { Day($0.at, a.calendar) > t - 7 }.count; Tile(tone: .menopause, icon: "thermometer.sun.fill", label: "Menopause", value: "\(n)", unit: "flashes this week", to: .menopause) { TinyBars(values: (0..<7).map { k in Double(m.records.menopause.flashes.filter { Day($0.at, a.calendar) == t - 6 + k }.count) }, ink: .white) } }
                if follow.contains(.labs) { let l = m.records.latestLabs; Tile(tone: .labs, icon: "testtube.2", label: "Lab results", value: l.isEmpty ? "Add one" : "\(l.count)", unit: l.isEmpty ? nil : "results", to: .labs) { TinyLabs(values: l.values.map(\.value)) } }
                if follow.contains(.pressure) { let p = a.data.pressure.last; Tile(tone: .heart, icon: "gauge.with.dots.needle.50percent", label: "Blood pressure", value: p.map { "\(w.number($0.upper))/\(w.number($0.lower))" } ?? "Add one", to: .pressure) { MiniPressure(readings: a.data.pressure.suffix(8)) } }
                if follow.contains(.medicines) { let k = m.records.medicines.filter { $0.to == nil }.count; Tile(tone: .labs, icon: "pills.fill", label: "Medicines", value: k == 0 ? "Add one" : "\(k)", unit: k == 0 ? nil : "taking now", to: .medicines) { VStack(alignment: .leading, spacing: 3) { ForEach(m.records.medicines.filter { $0.to == nil }.prefix(2)) { x in Text(x.name).font(.footnote.weight(.semibold)).lineLimit(1) } }.opacity(0.9).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading) } }
            }
            if have == .phone { WithWatchCard() }
            let c = a.lookBack(.month), week = c.isEmpty && !a.lookBack(.week).isEmpty
            if !c.isEmpty || week { Card(tone: .look, icon: "calendar", label: "Look back", title: week ? "See your week" : a.lookBackTitle(c, .month), note: "Your week, month, year and the years before.", to: .lookBack) { EmptyView() } }
            Button { m.sheet = .follow } label: { Row(icon: "plus.circle.fill", tint: Ink.act, title: "Add to Body", detail: "Weight, food, cycle, lab results and more") }.buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 8).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityIdentifier("followMore")
        }
    }
}
/// Tiny charts for tiles. Each has its own shape so the tiles can be told apart at a glance.
struct TinyBars: View { let values: [Double?], ink: Color
    var body: some View { let top = max(values.compactMap { $0 }.max() ?? 1, 0.001)
        HStack(alignment: .bottom, spacing: 5) { ForEach(Array(values.enumerated()), id: \.offset) { i, v in Capsule().fill(ink.opacity(v == nil ? 0.18 : i == values.count - 1 ? 1 : 0.6)).frame(maxWidth: 24).frame(height: v.map { max(5, 46 * CGFloat($0 / top)) } ?? 5) } }.frame(height: 46, alignment: .bottom).accessibilityHidden(true) } }
struct TinyRange: View { let heart: DayHeart?
    var body: some View { GeometryReader { g in let h = heart ?? DayHeart(), hi = CGFloat(max(100, h.high.max() ?? 100)), w = g.size.width / 24
        ZStack(alignment: .topLeading) { ForEach(0..<24, id: \.self) { i in if h.high[i] > 0 { let y = { (v: UInt8) in g.size.height * (1 - (CGFloat(v) - 40) / (hi - 40)) }; Capsule().fill(.white.opacity(0.85)).frame(width: w * 0.62, height: max(4, y(h.low[i]) - y(h.high[i]))).offset(x: CGFloat(i) * w, y: y(h.high[i])) } } } }.frame(height: 46).accessibilityHidden(true) } }
struct TinyCurve: View { let points: [EnergyPoint], now: EnergyPoint?
    var body: some View { Chart { ForEach(points) { p in AreaMark(x: .value("", p.minute), y: .value("", p.value)).interpolationMethod(.monotone).foregroundStyle(Color(0xFFFFFF, 0xFFD36B).opacity(0.5)); LineMark(x: .value("", p.minute), y: .value("", p.value)).interpolationMethod(.monotone).foregroundStyle(Tone.energy.ink).lineStyle(.init(lineWidth: 2.4, lineCap: .round)) }; if let n = now { PointMark(x: .value("", n.minute), y: .value("", n.value)).symbolSize(60).foregroundStyle(Tone.energy.ink) } }.chartXAxis(.hidden).chartYAxis(.hidden).chartXScale(domain: (points.first?.minute ?? 0)...max((points.last?.minute ?? 1), (points.first?.minute ?? 0) + 1)).chartYScale(domain: 0...105).frame(height: 46).accessibilityHidden(true) } }
struct TinySigns: View { let signs: [SignReading]
    var body: some View { HStack(spacing: 9) { ForEach(signs) { s in ZStack { Capsule().fill(.white.opacity(0.22)); Circle().fill(s.inside ? .white : Color(hex: 0xFFB45C)).frame(width: 13, height: 13).offset(y: 15 - 30 * CGFloat(min(1.2, max(-0.2, s.usual.position(s.value))))) }.frame(width: 17) }; Spacer(minLength: 0) }.frame(height: 46).accessibilityHidden(true) } }
struct TinyDots: View { let day: Int?, of: Int
    var body: some View { GeometryReader { g in let n = max(1, of), w = g.size.width / 14; ZStack(alignment: .topLeading) { ForEach(0..<n, id: \.self) { i in Circle().fill(.white.opacity(i < (day ?? 0) ? 0.95 : 0.3)).frame(width: w * 0.6, height: w * 0.6).offset(x: CGFloat(i % 14) * w, y: CGFloat(i / 14) * w + 8) } } }.frame(height: 46).accessibilityHidden(true) } }
struct TinyLabs: View { let values: [LabValue]
    var body: some View { let out = values.filter { $0.place == .above || $0.place == .below }.count; VStack(alignment: .leading, spacing: 6) { HStack(spacing: 4) { ForEach(0..<min(14, values.count), id: \.self) { i in Capsule().fill(i < out ? Color(hex: 0xFFC233) : Color(hex: 0x5FE0A6)).frame(width: 6, height: 24) } }; if !values.isEmpty { Text(out == 0 ? "All in the lab’s range" : "\(out) outside the range").font(.caption2.weight(.medium)).opacity(0.88) } }.frame(height: 46, alignment: .bottomLeading).accessibilityHidden(true) } }

struct FollowMoreView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        SheetFrame(title: "Add to Body", cancel: "Done") {
            Text("Each one gets its own tile and page. You can take it away again at any time.").font(.callout).foregroundStyle(Ink.sub)
            ForEach(Topic.allCases.filter { $0.optional }) { t in
                let on = m.records.follows(t)
                Button { toggle(t, on) } label: {
                    HStack(spacing: 14) {
                        Image(systemName: t.symbol).font(.title3.weight(.semibold)).foregroundStyle(.white).frame(width: 48, height: 48).background(t.tone.field, in: .rect(cornerRadius: 15, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) { Text(t.name).font(.headline).foregroundStyle(Ink.main); Text(t.about).font(.subheadline).foregroundStyle(Ink.sub).multilineTextAlignment(.leading) }.fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Image(systemName: on ? "checkmark.circle.fill" : "plus.circle").font(.title2).foregroundStyle(on ? Tone.recovery.text : Ink.act)
                    }.padding(14).background(Ink.card, in: .rect(cornerRadius: 22, style: .continuous))
                }.buttonStyle(.plain).accessibilityIdentifier("follow-\(t.rawValue)").accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
    private func toggle(_ t: Topic, _ on: Bool) {
        m.change { if on { $0.settings.follows.remove(t) } else { $0.settings.follows.insert(t) } }
        guard !on, !m.isExample else { if !on, let r = t.route { m.open(r, in: .body) }; return }
        Task { if [.weight, .food, .cycle, .pressure].contains(t) { try? await m.health.ask([t]); await m.readAgain() }; if let r = t.route { m.open(r, in: .body) } }
    }
}

// MARK: Moving between days

/// Previous day, date, next day. Placed at the top of screens that show one day.
struct DayStepper: View {
    @Environment(AppModel.self) private var m
    @Binding var day: Day
    let ink: Color
    let label: (Day) -> String
    var body: some View {
        HStack {
            step("chevron.left", "Earlier", day - 1)
            Text(label(day)).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
            step("chevron.right", "Later", day + 1).opacity(day >= m.today ? 0 : 1).disabled(day >= m.today)
        }.foregroundStyle(ink)
    }
    private func step(_ s: String, _ l: String, _ to: Day) -> some View { Button { withAnimation(.snappy) { day = to } } label: { Image(systemName: s).font(.subheadline.weight(.bold)).frame(width: 44, height: 36) }.accessibilityLabel(l) }
}

// MARK: Sleep

struct SleepView: View {
    @Environment(AppModel.self) private var m
    @State private var day: Day
    init(start: Day) { _day = State(initialValue: start) }
    var body: some View {
        let a = m.a, w = a.words
        SubjectPage(tone: .sleep, title: "Sleep") {
            DayStepper(day: $day, ink: .white) { $0 == a.today ? "Last night" : "Night to " + w.weekday($0) + ", " + w.date($0) }.padding(.bottom, 8)
            if let n = a.sleep[day] {
                HeroNumber(value: w.hm(n.asleep), unit: "asleep")
                HeroText(w.sleepTitle(n, usual: a.usualSleep(before: day)) + early(n))
                if n.main.hasStages { StageChart(night: n.main, words: w).padding(.top, 20); HeroNote("REM is the part when you dream most.") }
                else { HeroNote("Asleep \(w.time(n.main.start)), up \(w.time(n.main.end)). Sleep parts need an Apple Watch worn at night.") }
            } else { HeroTitle("No sleep recorded"); HeroText("Wear your watch to bed, or turn on Sleep in the Health app.").padding(.bottom, 30) }
        } cards: {
            if let n = a.sleep[day] {
                if n.main.hasStages {
                    let p: [(String, SleepStage)] = [("Deep", .deep), ("REM", .rem), ("Light", .light), ("Awake", .awake)], u = p.map { a.usualStage($0.1, before: day) }
                    if u.allSatisfy({ $0 != nil }) {
                        let out = zip(p, u).filter { !$1!.contains(n.main.minutes($0.1)) }
                        Card(tone: .sleep, icon: "moon.stars.fill", label: "Next to your usual", title: out.isEmpty ? "Every part was a normal amount" : out.count == 1 ? "\(out[0].0.0 == "Awake" ? "Time awake" : out[0].0.0 + " sleep") was \(n.main.minutes(out[0].0.1) > out[0].1!.high ? "longer" : "shorter") than usual" : "Some parts were different from usual") {
                            VStack(spacing: 14) { ForEach(Array(zip(p, u)), id: \.0.0) { q, r in HStack(spacing: 10) { Text(q.0).font(.subheadline.weight(.medium)).foregroundStyle(Ink.sub).lineLimit(1).minimumScaleFactor(0.7).frame(width: 54, alignment: .leading); RangeBar(low: r!.low, high: r!.high, value: n.main.minutes(q.1), span: 0...max(r!.high * 1.45, n.main.minutes(q.1) * 1.05)); Text(w.hm(n.main.minutes(q.1))).font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.7).frame(width: 64, alignment: .trailing) }.drawnText().accessibilityElement(children: .combine) } }
                            Legend(items: [.init(Tone.sleep.soft, "Your usual range"), .init(Color(0x1B3FC0, 0xFFFFFF), day == a.today ? "Last night" : "This night")])
                        }
                    }
                }
                let wk = a.sleep.recent(7, upTo: day), s = wk.map { a.sleep.asleepAt($0) }
                if wk.count >= 3 {
                    Card(tone: .sleep, icon: "bed.double.fill", label: "Your week", title: a.sleep.rhythm(upTo: day).map { w.bedtimeTitle($0, (s.max() ?? 0) - (s.min() ?? 0)) } ?? "Your last nights", note: "Each row is named for the morning you woke.", to: .sleepTime) { WeekNights(nights: wk, book: a.sleep, words: w, today: day) }
                }
                if day == a.today { BedtimeCard() }
                if let f = n.main.toFallAsleep { let x = a.sleep.recent(60, upTo: day - 1).compactMap(\.main.toFallAsleep); Card(tone: .sleep, icon: "zzz", label: "Falling asleep", title: "It took you \(w.number(f)) minutes", note: Usual(x, floor: 3).map { "Usually \(w.number(max(0, $0.low))) to \(w.number($0.high))." }) { EmptyView() } }
                if !n.naps.isEmpty { Card(tone: .sleep, icon: "sun.haze.fill", label: "Also that day", title: n.naps.count == 1 ? "A nap of \(w.hm(n.naps[0].asleep))" : "\(n.naps.count) naps, \(w.hm(n.naps.reduce(0) { $0 + $1.asleep })) in all", note: "Naps count toward your sleep for the day.") { EmptyView() } }
                if let p = m.clearPatterns.first(where: { [.fallAsleep, .sleepLength, .awake, .deep].contains($0.outcome) }) { Card(tone: .pattern, icon: "sparkle.magnifyingglass", label: "A pattern in your sleep", title: w.patternTitle(p, a.habit(p.habit)), to: .pattern(p.id)) { EmptyView() } }
            }
        }
    }
    private func early(_ n: Night) -> String {
        let deep = n.main.pieces.filter { $0.stage == .deep }, all = deep.reduce(0) { $0 + $1.minutes }
        guard all > 20 else { return "" }
        var s = 0.0
        for p in deep { s += p.minutes; if s >= all * 0.7 { return p.end.timeIntervalSince(n.main.start) < n.main.end.timeIntervalSince(n.main.start) * 0.55 ? " Most of your deep sleep came before \(m.a.words.clock((Double(m.calendar.minuteOfDay(p.end)) / 10).rounded(.up) * 10))." : "" } }
        return ""
    }
}

struct SleepTimeView: View {
    @Environment(AppModel.self) private var m
    @State private var span = 30
    var body: some View {
        let a = m.a, w = a.words, t = a.today, nights = a.sleep.recent(28, upTo: t), reg = a.sleep.regularity(upTo: t), r = a.sleep.rhythm(upTo: t)
        SubjectPage(tone: .sleep, title: "Your sleep over time") {
            if let g = reg {
                HeroTitle(w.regularityWord(g) + " sleep")
                HeroText("One line for each of your last \(nights.count) nights. The straighter the edges, the more regular.")
                NightRaster(nights: nights, book: a.sleep, words: w).padding(.top, 18)
                Legend(items: [.init(Color(hex: 0x93BAFF), "Work week"), .init(Color(hex: 0x8FF1FF), "Weekend"), .init(.white, "Deep sleep")]).foregroundStyle(.white).padding(.top, 10)
            } else { HeroTitle("Two weeks of nights are needed"); HeroText("You have \(nights.count) so far.").padding(.bottom, 24) }
        } cards: {
            let need = a.need, s = a.sleep.short(need.minutes, upTo: t)
            if s.nights >= 7 {
                Card(tone: .sleep, icon: "scalemass.fill", label: "Enough sleep?", title: s.minutes < 60 ? "You’re getting enough" : "About \(w.hm((s.minutes / 15).rounded() * 15)) short over two weeks", note: need.own ? "You seem to need about \(w.hm(need.minutes)). That comes from your own better nights." : "Adults are advised 7 to 9 hours. After two weeks this becomes your own number.") {
                    NeedBars(nights: days(t - 13, t).map { ($0, a.sleep[$0]?.asleepWithNaps) }, need: need.minutes, words: w)
                }
            }
            if let r, let wd = r.weekday, let we = r.weekend, let sh = r.weekendShift {
                Card(tone: .sleep, icon: "calendar", label: "Work week and weekend", title: abs(sh) < 30 ? "Weekends look like your work week" : "You sleep \(w.hm(abs(sh))) \(sh > 0 ? "later" : "earlier") on weekends", note: abs(sh) >= 60 ? "A shift this big can make Monday mornings harder, like a small jet lag." : "A small shift like this is easy on your body.") {
                    HStack(spacing: 12) { side("Work week", wd, r.asleep, w); side("Weekend", we, nil, w) }
                }
                if let b = r.bodyClock { Card(tone: .sleep, icon: "clock.fill", label: "Your body clock", title: b - 720 < 180 ? "You lean toward mornings" : b - 720 > 330 ? "You lean toward evenings" : "You’re in the middle, like most people", note: "Judged by when you sleep on days off.") { ClockLine(value: b - 720) } }
            }
            let p = days(t - 89, t).compactMap { d in a.sleep[d].map { LongLine.P(day: d, value: $0.asleep / 60) } }
            if p.count >= 14 { Card(tone: .sleep, icon: "chart.line.uptrend.xyaxis", label: "Last three months", title: "Hours asleep, week by week", note: "Each point is the average of seven nights.", touchable: true) { LongLine(points: rolling(p), tone: .sleep, words: w, show: { w.hm($0 * 60) }, axis: { w.number($0, 1) + "h" }, height: 190, pickText: { "Week to " + w.date($0) }) } }
        }
    }
    private func side(_ t: String, _ v: Double, _ at: Double?, _ w: Words) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t).font(.footnote.weight(.medium)).foregroundStyle(Ink.sub); Text(w.hm(v)).font(.title2.weight(.bold)).foregroundStyle(Ink.main); Text("a night").font(.footnote).foregroundStyle(Ink.sub) }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Ink.track, in: .rect(cornerRadius: 18, style: .continuous)) }
    private func rolling(_ p: [LongLine.P]) -> [LongLine.P] { p.enumerated().compactMap { i, x in let k = p.filter { $0.day <= x.day && $0.day > x.day - 7 }; return (i % 4 == 0 || i == p.count - 1) && k.count >= 4 ? .init(day: x.day, value: Stats.mean(k.map(\.value))) : nil } }
}
/// Each night against what is needed. The line is the need.
/// The last few readings, each from its lower to its upper number.
struct MiniPressure: View {
    let readings: ArraySlice<Pressure>
    var body: some View {
        GeometryReader { g in
            let lo = (readings.map(\.lower).min() ?? 60) - 4, hi = (readings.map(\.upper).max() ?? 130) + 4, y = { (v: Double) in g.size.height * CGFloat((hi - v) / (hi - lo)) }
            HStack(alignment: .top, spacing: 0) { ForEach(Array(readings.enumerated()), id: \.offset) { i, p in
                Capsule().fill(.white.opacity(i == readings.count - 1 ? 1 : 0.5)).frame(width: 8, height: max(8, y(p.lower) - y(p.upper))).offset(y: y(p.upper)).frame(maxWidth: .infinity)
            } }
        }.accessibilityHidden(true)
    }
}
struct NeedBars: View {
    let nights: [(Day, Double?)], need: Double, words: Words
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) { Capsule().fill(Ink.main).frame(width: 18, height: 2.5); Text("What you need, \(words.hm(need))").font(.footnote.weight(.semibold)) }.accessibilityHidden(true)
            chart
        }
    }
    private var chart: some View {
        Chart {
            ForEach(nights, id: \.0) { d, v in if let v { BarMark(x: .value("", d.n), yStart: .value("", need / 60), yEnd: .value("", v / 60), width: .fixed(13)).cornerRadius(5).foregroundStyle(v >= need ? AnyShapeStyle(LinearGradient(colors: [Tone.sleep.mark, Tone.sleep.soft], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Ink.moveSoft)) } }
            RuleMark(y: .value("", need / 60)).lineStyle(.init(lineWidth: 2)).foregroundStyle(Ink.main)
        }
        .chartXAxis { AxisMarks(values: nights.enumerated().filter { $0.offset % 3 == 1 }.map(\.element.0.n)) { v in AxisValueLabel(anchor: .top, collisionResolution: .disabled) { if let n = v.as(Int.self) { Text(words.date(Day(n))).font(.caption.weight(.medium)).foregroundStyle(Ink.axis).fixedSize() } } } }
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { v in AxisGridLine().foregroundStyle(Ink.grid); AxisValueLabel { if let h = v.as(Double.self) { Text(words.number(h, h == h.rounded() ? 0 : 1) + "h").font(.caption.weight(.medium)).foregroundStyle(Ink.axis) } } } }
        .chartYScale(domain: .automatic(includesZero: false)).chartXScale(domain: Double(nights.first?.0.n ?? 0) - 0.7...Double(nights.last?.0.n ?? 1) + 0.7).frame(height: 170).drawnText()
        .accessibilityElement(children: .ignore).accessibilityLabel("\(nights.filter { ($0.1 ?? 0) >= need }.count) of \(nights.filter { $0.1 != nil }.count) nights reached what you need")
    }
}
struct ClockLine: View { let value: Double
    var body: some View { VStack(spacing: 6) { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(LinearGradient(colors: [Color(hex: 0xFFC46B), Color(hex: 0x7DB1FF), Color(hex: 0x1B36A8)], startPoint: .leading, endPoint: .trailing)).frame(height: 12); Circle().fill(Ink.main).overlay { Circle().strokeBorder(Ink.card, lineWidth: 3) }.frame(width: 24, height: 24).offset(x: (g.size.width - 24) * CGFloat(min(1, max(0, (value - 60) / 390)))) }.frame(maxHeight: .infinity) }.frame(height: 26); HStack { Text("Early"); Spacer(); Text("Late") }.font(.footnote.weight(.medium)).foregroundStyle(Ink.sub) }.accessibilityHidden(true) } }

struct TonightView: View {
    @Environment(AppModel.self) private var m
    @State private var wake = Clock.now
    @State private var ready = false
    var body: some View {
        let a = m.a, w = a.words, s = a.sleep.short(a.need.minutes, upTo: a.today), at = m.calendar.minuteOfDay(wake), t = a.sleep.tonight(need: a.need.minutes, short: s.minutes, wake: at, d: a.today), enough = a.sleep.recent(28, upTo: a.today).count >= 5
        SubjectPage(tone: .sleep, title: "Tonight") {
            if enough {
                Text("Lights out around").font(.title3.weight(.medium)).opacity(0.88)
                HeroNumber(value: w.pastNoon((t.lightsOut / 5).rounded() * 5))
                NightPlan(lights: t.lightsOut, asleep: t.asleep, up: Double(at) + 720, sleep: a.need.minutes + min(30, s.minutes / 7), words: w).padding(.top, 20)
                HeroNote("You usually take \(w.number(t.toFallAsleep)) minutes to fall asleep." + (s.minutes >= 60 ? " The plan includes short wake-ups, and a little extra because you’re short on sleep." : ""))
            } else { HeroTitle("Five nights are needed first"); HeroText("Then PulseCore can work back from when you want to get up.") }
        } cards: {
            Group_(note: "Changing this here changes it for every day.") {
                DatePicker(selection: $wake, displayedComponents: .hourAndMinute) { Row(icon: "alarm.fill", tint: Tone.sleep.text, title: "Get up at") { EmptyView() } }
                Row(icon: "moon.zzz.fill", tint: Tone.sleep.text, title: "Sleep you need", detail: a.need.own ? "From your own nights" : "Recommended for adults") { Text(w.hm(a.need.minutes)).font(.headline) }
                NavigationLink(value: Route.reminders) { Row(icon: "bell.fill", tint: Tone.sleep.text, title: "Remind me to wind down", detail: m.records.settings.reminders.bedtime ? "On" : "Off") }.buttonStyle(.plain)
            }
            if let p = m.clearPatterns.first(where: { $0.outcome == .fallAsleep }) { Card(tone: .pattern, icon: "sparkle.magnifyingglass", label: "What goes along with falling asleep", title: w.patternTitle(p, a.habit(p.habit)), to: .pattern(p.id)) { EmptyView() } }
        }
        .onAppear { if !ready { wake = m.today.date(m.calendar).addingTimeInterval(Double(m.wakeAt) * 60); ready = true } }
        .onChange(of: wake) { if ready, m.calendar.minuteOfDay(wake) != m.wakeAt { m.change { $0.profile.wakeAt = m.calendar.minuteOfDay(wake) } } }
    }
}
/// Tonight as one line: winding down, asleep, up.
struct NightPlan: View {
    let lights: Double, asleep: Double, up: Double, sleep: Double, words: Words
    var body: some View {
        let a = lights - 45, all = up - a
        VStack(spacing: 8) {
            GeometryReader { g in let x = { (v: Double) in g.size.width * CGFloat((v - a) / all) }
                HStack(spacing: 3) { RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0xFFC46B)).frame(width: x(lights) - 3); RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0x93BAFF).opacity(0.7)).frame(width: max(6, x(asleep) - x(lights) - 3)); RoundedRectangle(cornerRadius: 18).fill(LinearGradient(colors: [.white, Color(hex: 0x8FB6FF)], startPoint: .leading, endPoint: .trailing)).overlay { Label(words.hm(sleep) + " asleep", systemImage: "moon.stars.fill").font(.headline).foregroundStyle(Color(hex: 0x0E1850)) } } }.frame(height: 58)
            HStack(alignment: .top, spacing: 22) { stamp("Wind down", a); stamp("Asleep", asleep); Spacer(); stamp("Get up", up) }
        }.accessibilityElement(children: .combine)
    }
    private func stamp(_ t: String, _ v: Double) -> some View { VStack(alignment: .leading, spacing: 0) { Text(t).font(.footnote).opacity(0.88); Text(words.pastNoon((v / 5).rounded() * 5)).font(.subheadline.weight(.bold)) } }
}

// MARK: Heart

struct HeartView: View {
    @Environment(AppModel.self) private var m
    @State private var day: Day
    init(start: Day) { _day = State(initialValue: start) }
    var body: some View {
        let a = m.a, w = a.words, t = a.today, r = a.data.latest(.restingHeart, upTo: t), u = a.baseline.usual(.restingHeart, before: t), shown = a.data.heart[day - 1] != nil ? day - 1 : day, h = a.data.heart[shown]
        SubjectPage(tone: .heart, title: "Heart") {
            if let r {
                HeroNumber(value: w.number(r.value), unit: "beats a minute at rest")
                HeroText(u.map { w.against(r.value, $0) { w.number($0) } } ?? "Your usual range appears after 14 days.")
            } else { HeroTitle("No heart rate yet"); HeroText("Your watch measures it while you wear it.") }
            if let h {
                let k = a.workouts(on: shown).filter { $0.topHeart != nil }.max { $0.topHeart! < $1.topHeart! }
                Text(k.map { "\(w.when(shown, today: t)) it worked hardest on your \(w.activity($0.activity).lowercased())" } ?? "\(w.when(shown, today: t)), hour by hour").font(.headline).padding(.top, 22).padding(.bottom, 10)
                HourlyHeart(heart: h, mark: k.map { (m.calendar.minuteOfDay($0.start), "\(Int($0.topHeart!)) on your \(w.activity($0.activity).lowercased())") }, asleepUntil: a.sleep[shown].map { m.calendar.minuteOfDay($0.main.end) }, words: w)
                HeroNote("Each bar is one hour, from the lowest to the highest beats a minute.")
            }
        } cards: {
            if let e = a.data.recordings.first {
                Card(tone: .heart, icon: "waveform.path.ecg", label: "Heart recording", trailing: w.when(Day(e.at, a.calendar), today: t), title: ecgTitle(e), note: "Made with the ECG app on your watch. This isn’t a medical check.", to: .recordings) { BeatTrace(recording: e) }
            }
            let wk = weekly(.restingHeart, 26)
            if wk.count >= 6 {
                Card(tone: .heart, icon: "chart.line.downtrend.xyaxis", label: "Six months", title: change(wk), note: "Average for each week, in beats a minute. A slow change like this is easy to miss day to day.", touchable: true) { LongLine(points: wk, tone: .heart, words: w, show: { w.number($0) }, axis: { w.number($0) }, pickText: { "Week of " + w.date($0) }) }
            }
            if let v = a.data.latest(.variation, upTo: t), let x = a.baseline.usual(.variation, before: v.day) {
                Card(tone: .heart, icon: "arrow.left.and.right", label: "Heartbeat variation", title: x.contains(v.value) ? "Your heartbeat varies as usual" : v.value > x.high ? "It varied more than usual, often a sign of rest" : "It varied less than usual", to: .variation) { HStack(spacing: 12) { RangeBar(low: x.low, high: x.high, value: v.value, tone: .heart); Text(w.place(v.value, x.low, x.high)).font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).fixedSize() } }
            }
            if let x = a.data.latest(.walkingHeart, upTo: t), let u = a.baseline.usual(.walkingHeart, before: x.day) { Card(tone: .heart, icon: "figure.walk", label: "While walking", title: "\(w.number(x.value)) beats a minute on average", note: w.against(x.value, u) { w.number($0) }) { EmptyView() } }
            Card(tone: .training, icon: "lungs.fill", label: "Fitness", title: "See how fit your heart is", to: .fitness) { EmptyView() }
        }
    }
    private func ecgTitle(_ e: HeartRecording) -> String { e.result == "sinus rhythm" ? "Your last one had a steady rhythm" : e.result.hasPrefix("inconclusive") ? "Your watch couldn’t tell from the last one" : e.result == "atrial fibrillation" ? "Your last one showed an uneven rhythm. Show it to a doctor." : "Your last recording" }
    private func weekly(_ k: Metric, _ n: Int) -> [LongLine.P] { let t = m.today; return (0..<n).reversed().compactMap { i in let b = t - i * 7, v = m.a.data.series(k, b - 6, b).map(\.value); return v.count >= 3 ? .init(day: b - 6, value: Stats.mean(v)) : nil } }
    private func change(_ p: [LongLine.P]) -> String {
        let w = m.a.words, a = Stats.mean(p.prefix(3).map(\.value)), b = Stats.mean(p.suffix(3).map(\.value))
        let from = p[0].value, to = p[p.count - 1].value, month = Words.months[p[0].day.month - 1]
        if abs(a - b) < 1.5 { return "Steady around \(w.number(b))" }
        // The words use the two numbers written on the chart, when they tell the same story.
        return (to < from) == (b < a) && abs(to - from) >= 1 ? "\(b < a ? "Down" : "Up") from \(w.number(from)) in \(month) to \(w.number(to)) now" : "A little \(b < a ? "lower" : "higher") than in \(month)"
    }
}

struct VariationView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, v = a.data.series(.variation, t - 29, t), u = v.last.flatMap { a.baseline.usual(.variation, before: $0.day) }
        SubjectPage(tone: .heart, title: "Heartbeat variation") {
            if let l = v.last {
                HeroTitle(u.map { l.value < $0.low ? "It varied less than usual" : l.value > $0.high ? "It varied more than usual" : "It varied as usual last night" } ?? "Your usual range appears after 14 nights")
                HeroText("How much the gaps between your heartbeats change. When you’re rested, they usually change more.")
                NightDots(values: v.map { ($0.day, $0.value) }, low: u?.low, high: u?.high, words: w).padding(.top, 18)
                HeroNote("Each dot is one night, higher when it varied more. The band is your usual range.")
            } else { HeroTitle("Nothing recorded yet"); HeroText("Your watch measures this while you sleep.") }
        } cards: {
            Card(tone: .heart, icon: "questionmark.circle.fill", label: "What is this?", title: "A steady heart isn’t a perfect clock", note: "The time between beats changes a little all the time. When you’re rested it usually changes more. After a hard day, alcohol or stress it often changes less. It is very personal, so comparing it with other people says little.") { GapPicture() }
            if let p = m.clearPatterns.first(where: { $0.outcome == .variation }) { Card(tone: .pattern, icon: "sparkle.magnifyingglass", label: "A pattern", title: w.patternTitle(p, a.habit(p.habit)), to: .pattern(p.id)) { EmptyView() } }
        }
    }
}
struct NightDots: View {
    let values: [(Day, Double)], low: Double?, high: Double?, words: Words
    var body: some View {
        Chart {
            if let l = low, let h = high { RectangleMark(yStart: .value("", l), yEnd: .value("", h)).foregroundStyle(.white.opacity(0.16)) }
            ForEach(values, id: \.0) { d, v in
                let out = low.map { v < $0 } ?? false || high.map { v > $0 } ?? false
                LineMark(x: .value("", d.n), y: .value("", v)).lineStyle(.init(lineWidth: 1.4)).foregroundStyle(.white.opacity(0.35))
                PointMark(x: .value("", d.n), y: .value("", v)).symbolSize(d == values.last?.0 ? 170 : 58).foregroundStyle(out ? Color(hex: 0xFFC46B) : .white)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false)).chartXScale(domain: ((values.first?.0.n ?? 0) - 1)...((values.last?.0.n ?? 1) + 1))
        .chartXAxis { AxisMarks(values: values.enumerated().filter { $0.offset % 7 == 0 }.map(\.element.0.n)) { v in AxisValueLabel { if let n = v.as(Int.self) { Text(words.date(Day(n))).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.86)) } } } }
        .chartYAxis(.hidden)
        .frame(height: 220).drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Heartbeat variation over \(values.count) nights")
    }
}
/// Beats with uneven gaps between them.
struct GapPicture: View {
    var body: some View {
        let gaps: [CGFloat] = [0.92, 1.08, 0.97, 1.12, 0.91]
        HStack(spacing: 0) { ForEach(0..<6, id: \.self) { i in Image(systemName: "heart.fill").font(.footnote).foregroundStyle(Tone.heart.mark); if i < 5 { VStack(spacing: 2) { Text(["0.92", "1.08", "0.97", "1.12", "0.91"][i]).font(.caption2.weight(.semibold)).foregroundStyle(Ink.sub); Rectangle().fill(Tone.heart.soft).frame(height: 2) }.frame(maxWidth: .infinity).scaleEffect(x: gaps[i]) } } }
            .drawnText().accessibilityElement(children: .ignore).accessibilityLabel("Gaps between heartbeats, from 0.91 to 1.12 seconds")
    }
}

/// Apple's result in everyday words. Apple's own name stands on the page of the recording.
private func rhythm(_ r: String) -> String {
    r == "sinus rhythm" ? "A steady rhythm" : r == "atrial fibrillation" ? "An uneven rhythm. Show it to a doctor." : r.hasPrefix("inconclusive") ? "Your watch couldn’t tell" : r.prefix(1).uppercased() + r.dropFirst()
}
struct RecordingsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words
        PlainPage(title: "Heart recordings", wash: .heart) {
            if a.data.recordings.isEmpty { NotYet(title: "No recordings yet", text: "Open the ECG app on your Apple Watch and hold the crown for 30 seconds. It then shows up here.", icon: "waveform.path.ecg") }
            else {
                Text("Made with the ECG app on your watch.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
                ForEach(a.data.recordings) { e in
                    Card(tone: .heart, icon: "waveform.path.ecg", label: w.when(Day(e.at, a.calendar), today: a.today) + ", " + w.time(e.at), title: rhythm(e.result), note: e.average.map { "\(w.number($0)) beats a minute." }, to: .recording(e.id)) { BeatTrace(recording: e, showBeat: false, height: 110) }
                }
                Text("If you feel unwell, don’t wait for a recording. Call a doctor or emergency services.").font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6)
            }
        }
    }
}
struct RecordingView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    var body: some View {
        let w = m.a.words
        PlainPage(title: "Heart recording", wash: .heart) {
            if let e = m.a.data.recordings.first(where: { $0.id == id }) {
                Text(rhythm(e.result)).font(.largeTitle.weight(.bold))
                Text("\(w.dateYear(Day(e.at, m.calendar))) at \(w.time(e.at))" + (e.average.map { ". \(w.number($0)) beats a minute." } ?? ".") + " Apple’s name for it: \(e.result).").foregroundStyle(Ink.sub)
                Card(tone: .heart, icon: "arrow.left.and.right", label: "The first 10 seconds", title: nil, note: "Swipe sideways. One small square is 0.2 seconds.") {
                    ScrollView(.horizontal) { BeatTrace(recording: e, seconds: min(10, Double(e.wave.count) / e.rate), height: 190).frame(width: 1000) }.scrollIndicators(.visible)
                }
                Card(tone: .heart, icon: "info.circle.fill", label: "What it can and can’t show", title: "It looks at your rhythm", note: "It can’t find a heart attack, a blood clot or a stroke. To share the full recording with a doctor, open it in the Health app and export the PDF there.") { EmptyView() }
            }
        }
    }
}

struct PressureView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, p = a.data.pressure
        SubjectPage(tone: .heart, title: "Blood pressure") {
            if let l = p.last {
                HeroNumber(value: "\(w.number(l.upper))/\(w.number(l.lower))", unit: { let d = w.when(Day(l.at, a.calendar), today: a.today); return ["Today", "Yesterday"].contains(d) ? d.lowercasedFirst : "on \(d)" }())
                let x = p.suffix(8)
                HeroText(x.count >= 3 ? "Your last \(x.count) average \(w.number(Stats.mean(x.map(\.upper)))) over \(w.number(Stats.mean(x.map(\.lower)))). Single readings jump around." : "A few readings say more than one.")
                PressureBars(readings: p, words: w, cal: a.calendar).padding(.top, 16)
                HeroNote("Each bar goes from the lower number to the upper number.")
            } else { HeroTitle("No readings yet"); HeroText("Readings from a cuff that saves to Apple Health show up here. You can also type them in.") }
        } cards: {
            Button("Add a reading") { m.sheet = .addPressure }.buttonStyle(MainButton())
            if !p.isEmpty { Group_(title: "All readings") { ForEach(p.reversed().prefix(12)) { r in Row(title: "\(w.number(r.upper)) over \(w.number(r.lower))", detail: w.when(Day(r.at, a.calendar), today: a.today) + ", " + w.time(r.at)) { Text(r.source).font(.footnote).foregroundStyle(Ink.sub).lineLimit(1) } } } }
            Card(tone: .heart, icon: "stethoscope", label: "What the numbers mean for you", title: "Ask your doctor for your own range", note: "It depends on your age, health and medicines. If the upper number is over 180 or the lower over 120 and you feel unwell, call emergency services.") { EmptyView() }
        }
    }
}
struct AddPressureView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var up = 118
    @State private var low = 76
    @State private var at = Clock.now
    var body: some View {
        SheetFrame(title: "Blood pressure", done: "Save", canDone: up > low, action: save) {
            HStack(spacing: 0) { wheel("Upper number", $up, 70...230); Text("over").font(.title3).foregroundStyle(Ink.sub); wheel("Lower number", $low, 40...140) }.background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
            Group_ { DatePicker("When", selection: $at, in: ...Date.now).frame(minHeight: 48) }
            Text("Sit still for five minutes first, with your arm at heart height.").font(.footnote).foregroundStyle(Ink.sub)
        }
    }
    private func wheel(_ t: String, _ b: Binding<Int>, _ r: ClosedRange<Int>) -> some View { VStack { Text(t).font(.footnote.weight(.semibold)).foregroundStyle(Ink.sub).padding(.top, 14); Picker(t, selection: b) { ForEach(r, id: \.self) { Text("\($0)").tag($0) } }.pickerStyle(.wheel).frame(height: 150) } }
    private func save() {
        let p = Pressure(at: at, upper: Double(up), lower: Double(low), source: "You")
        if m.records.settings.saveToHealth, !m.isExample { Task { do { try await m.health.savePressure(p); await m.readHealth() } catch { m.change { $0.pressure.append(p) } } } } else { m.change { $0.pressure.append(p) } }
        m.say("Saved"); dismiss()
    }
}

// MARK: Energy and stress

struct EnergyView: View {
    @Environment(AppModel.self) private var m
    let day: Day
    var body: some View {
        // Early in the day there is little to see yet, so yesterday's whole curve is shown.
        let a = m.a, w = a.words, t = a.today, early = day == t && a.calendar.component(.hour, from: a.now) < 15, d = early && a.energy(t - 1) != nil ? t - 1 : day, e = a.energy(d)
        SubjectPage(tone: .energy, title: "Energy and stress") {
            if let e {
                HeroTitle(w.bestTime(e))
                HeroText(d == t ? w.energyTitle(e) : "\(w.when(d, today: t))\(e.dip == nil ? " was strongest in the morning and wound down slowly." : ": strong until noon, a dip in the afternoon, then winding down.")")
                EnergyCurve(day: e, words: w, workouts: a.workouts(on: d).filter { $0.minutes >= 20 && $0.activity != .walk }.map { (a.calendar.minuteOfDay($0.start), w.activity($0.activity)) }).padding(.top, 12)
                HeroNote("Our own estimate from sleep, your daily rhythm and what you did. It has nothing to do with calories.")
            } else { HeroTitle("Energy needs a night of sleep"); HeroText("Wear your watch to bed, and it will be here in the morning.") }
        } cards: {
            let g = a.stress.grid(upTo: t - 1)
            if a.stress.ready { Card(tone: .energy, icon: "waveform", label: "Stress, last 4 weeks", title: w.stressTitle(g), note: "Tense means your body was worked up while you sat still.", to: .stressDay(t - 1)) { StressGrid(cells: g, words: w) } }
            else { NotYet(title: "Stress needs a week with your watch on", text: "It compares your heart rate while sitting still with your own calm hours.", icon: "waveform") }
            let f = days(t - 7, t - 1).compactMap { d in a.records.checkIns[d]?.stress.flatMap { s in a.stressHistory[d].map { FeltAndSeen.D(day: d, felt: Double(s - 1) * 2.5, seen: $0) } } }.suffix(6)
            if f.count >= 3, let x = f.max(by: { abs($0.felt - $0.seen) < abs($1.felt - $1.seen) }) {
                Card(tone: .energy, icon: "person.wave.2.fill", label: "How you felt", title: abs(x.felt - x.seen) < 2 ? "You and your watch agreed" : "\(w.weekday(x.day)) felt \(x.felt > x.seen ? "worse" : "better") than it looked", note: "Both count. A watch can’t know the reason.") {
                    Legend(items: [.init(Ink.said, "You said", diamond: true), .init(Ink.low, "Your watch showed")]); FeltAndSeen(days: Array(f), words: w)
                }
            }
            Card(tone: .energy, icon: "wind", label: "Slow breathing", title: "Take a slow minute", note: "Breathing slowly can help your body settle.", touchable: true) { Button("Start") { m.sheet = .breathe }.buttonStyle(MainButton()) }
            if let p = m.clearPatterns.first(where: { [.energyFelt, .stressSeen, .moodFelt].contains($0.outcome) }) { Card(tone: .pattern, icon: "sparkle.magnifyingglass", label: "A pattern", title: w.patternTitle(p, a.habit(p.habit)), to: .pattern(p.id)) { EmptyView() } }
        }
    }
}

struct StressDayView: View {
    @Environment(AppModel.self) private var m
    @State private var day: Day
    init(start: Day) { _day = State(initialValue: start) }
    var body: some View {
        let a = m.a, w = a.words, s = a.stress.day(day), avg = a.stressHistory[day]
        SubjectPage(tone: .energy, title: "A day of stress") {
            DayStepper(day: $day, ink: Tone.energy.ink) { w.when($0, today: a.today) }.padding(.bottom, 8)
            HeroTitle(avg.map { $0 < 3.5 ? "A mostly calm day" : $0 < 6 ? "A day in the middle" : "A tense day" } ?? "Not enough readings this day")
            HeroText(peak(s, w))
            StressDay(states: s, words: w).padding(.top, 18)
            FlowLayout(spacing: 14, line: 6) { key(Color(0x231500, 0xFFE3A3).opacity(0.38), "Calm"); key(Color(0xE8650A, 0xFFA23E), "Medium"); key(Color(0xC21733, 0xFF4F62), "Tense"); key(Color(0x0D6D3C, 0x35BE6D), "Moving"); key(Color(0x2A4FC4, 0x7DB1FF), "Asleep") }.padding(.top, 12)
            HeroNote("Taller bars mean your body was more worked up while still. Gaps are times without a reading. They’re left empty, never guessed.")
        } cards: {
            let still = s.compactMap { if case .level(let x) = $0 { x } else { nil } }
            if still.count >= 24 {
                let c = [still.filter { $0 < 3.5 }.count, still.filter { $0 >= 3.5 && $0 < 6 }.count, still.filter { $0 >= 6 }.count]
                Card(tone: .energy, icon: "chart.bar.fill", label: "While you were still", title: "\(w.hm(Double(c[0]) * 5)) calm, \(w.hm(Double(c[2]) * 5)) tense") {
                    GeometryReader { g in HStack(spacing: 3) { ForEach(0..<3, id: \.self) { i in RoundedRectangle(cornerRadius: 9, style: .continuous).fill([Ink.calm[1], Color(0xFF9142, 0xE8803A), Ink.calm[3]][i]).frame(width: max(c[i] == 0 ? 0 : 6, (g.size.width - 6) * CGFloat(c[i]) / CGFloat(still.count))) } } }.frame(height: 34).accessibilityHidden(true)
                }
            }
            Card(tone: .energy, icon: "info.circle.fill", label: "Good to know", title: "Your body, not your mood", note: "Coffee, heat, excitement and worry can all look the same here. Workouts, walking and the half hour after them are left out.") { EmptyView() }
        }
    }
    private func key(_ c: Color, _ t: String) -> some View { HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10); Text(t).font(.footnote.weight(.medium)) } }
    private func peak(_ s: [StressState], _ w: Words) -> String {
        var best: (Int, Double)?
        for h in 0..<24 { let v = s[(h * 12)..<(h * 12 + 12)].compactMap { if case .level(let x) = $0 { x } else { nil } }; if v.count >= 5 { let a = Stats.mean(v); if a > (best?.1 ?? 0) { best = (h, a) } } }
        return best.map { "Your tensest hour was around \(w.hour(Double($0.0 * 60)))." } ?? "Your watch was off, or you were moving most of the time."
    }
}

struct BreatheView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var minutes = 2
    @State private var from: Date?
    @State private var inhale = false
    @State private var done = false
    var body: some View {
        VStack(spacing: 26) {
            HStack { Button("Close") { stop(finished: false) }.font(.headline); Spacer() }
            Spacer()
            ZStack {
                ForEach(0..<4, id: \.self) { i in Circle().fill(Tone.energy.ink.opacity(0.08)).scaleEffect((inhale ? 1 : 0.68) * (1 - 0.12 * CGFloat(i))) }
                Text(done ? "Well done" : from == nil ? "In for 4, out for 6" : inhale ? "Breathe in" : "Breathe out").font(.title2.weight(.bold)).contentTransition(.opacity)
            }.frame(width: 310, height: 310)
            Spacer()
            if done { Button("Done") { dismiss() }.buttonStyle(MainButton()) }
            else if from == nil { Segments(options: [(1, "1 minute"), (2, "2 minutes"), (5, "5 minutes")], pick: $minutes, onField: true, ink: Tone.energy.ink); Button("Start") { from = .now }.buttonStyle(MainButton()) }
            else { TimelineView(.periodic(from: .now, by: 1)) { c in Text(m.words.hm(max(0, Double(minutes) - c.date.timeIntervalSince(from ?? .now) / 60).rounded(.up)) + " left").font(.headline).opacity(0.8) } }
        }
        .foregroundStyle(Tone.energy.ink).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Tone.energy.field)
        .task(id: from) {
            guard let f = from else { return }
            while !Task.isCancelled, Date.now.timeIntervalSince(f) < Double(minutes) * 60 {
                withAnimation(still ? nil : .easeInOut(duration: 4)) { inhale = true }; try? await Task.sleep(for: .seconds(4))
                withAnimation(still ? nil : .easeInOut(duration: 6)) { inhale = false }; try? await Task.sleep(for: .seconds(6))
            }
            if !Task.isCancelled { stop(finished: true) }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: inhale)
    }
    private func stop(finished: Bool) {
        if let f = from, finished {
            let e = Date.now
            if m.records.settings.saveToHealth, !m.isExample { Task { try? await m.health.saveMindful(f, e) } } else { m.change { $0.entries.append(.init(metric: .mindful, value: Double(minutes), at: e)) } }
            done = true
        } else { dismiss() }
    }
}

// MARK: Movement

struct MovementView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, v = a.data.series(.steps, t - 7, t - 1).map(\.value), u = Usual(a.data.series(.steps, t - 67, t - 8).map(\.value), floor: 500), wheel = a.data.latest(.pushes, upTo: t).map { t - $0.day < 30 } ?? false, k: Metric = wheel ? .pushes : .steps
        SubjectPage(tone: .movement, title: "Movement") {
            if v.isEmpty && !wheel { HeroTitle("No steps yet"); HeroText("Your iPhone counts them while you carry it.") }
            else {
                let x = wheel ? a.data.series(.pushes, t - 7, t - 1).map(\.value) : v
                HeroNumber(value: w.number((Stats.mean(x) / 100).rounded() * 100), unit: wheel ? "pushes a day" : "steps a day")
                HeroText(u.map { Stats.mean(v) > $0.high ? "More than usual for you this week." : Stats.mean(v) < $0.low ? "Fewer than usual for you this week." : "About your usual this week." } ?? "Your last seven days.")
                DayBars(bars: days(t - 7, t - 1).map { .init(day: $0, value: a.data[k, $0]) }, tone: .movement, words: w, low: wheel ? nil : u?.low, high: wheel ? nil : u?.high, onField: true, today: t) { $0 >= 1000 ? w.number($0 / 1000, 1) + "k" : w.number($0) }.padding(.top, 14)
                HeroNote("The lighter band is where most of your days are.")
            }
        } cards: {
            if a.data.heart.count >= 7 { Card(tone: .movement, icon: "clock.fill", label: "When you move", title: whenTitle(a, w), note: "Average steps for each hour, over four weeks.") { HourClock(steps: hours(a), words: w) } }
            let walk: [(String, Metric, (Double) -> String)] = [("Walking speed", .walkingSpeed, { w.number(w.distanceValue($0), 1) + (w.metric ? " km/h" : " mph") }), ("Step length", .stepLength, { w.length($0) }), ("Steadiness", .steadiness, { w.number($0) + "%" }), ("Climbing stairs", .stairsUp, { w.number($0, 1) })]
            let have = walk.compactMap { n, k, f in a.data.latest(k, upTo: t).flatMap { l in Usual(a.data.series(k, t - 120, t).map(\.value), floor: 0.01, need: 6).map { (n, l.value, $0, f) } } }
            if !have.isEmpty { Card(tone: .movement, icon: "shoeprints.fill", label: "How you walk", title: have.allSatisfy { $0.2.position($0.1) > -0.2 } ? "Your walking is steady" : "Your walking changed a little", note: "Your iPhone measures this in your pocket on flat ground.") { VStack(spacing: 14) { ForEach(have, id: \.0) { n, v, u, f in VStack(spacing: 5) { HStack { Text(n).foregroundStyle(Ink.sub); Spacer(); Text(n == "Climbing stairs" ? w.place(v, u.low, u.high) : f(v)).fontWeight(.semibold).foregroundStyle(Ink.main) }.font(.subheadline); RangeBar(low: u.low, high: u.high, value: v, tone: .movement) }.accessibilityElement(children: .combine) } } } }
            let sun = a.data.series(.daylight, t - 14, t - 1).map(\.value)
            if sun.count >= 5 { Card(tone: .energy, icon: "sun.max.fill", label: "Daylight", title: "About \(w.hm((Stats.mean(sun) / 5).rounded() * 5)) outside a day", note: "Morning light helps many people fall asleep at night.") { DayBars(bars: days(t - 7, t - 1).map { .init(day: $0, value: a.data[.daylight, $0]) }, tone: .energy, words: w, low: nil, high: nil, today: t) { w.hm($0) } } }
            let loud = a.data.series(.headphones, t - 14, t).map(\.value)
            if loud.count >= 5 { let x = Stats.mean(loud); Card(tone: .movement, icon: "headphones", label: "Headphones", title: x < 80 ? "Your volume is fine" : "A bit loud for every day", note: "About \(w.number(x)) decibels on average. Up to 80 is fine for 40 hours a week.") { EmptyView() } }
        }
    }
    private func hours(_ a: Analysis) -> [Double] { let d = days(a.today - 28, a.today - 1).compactMap { a.data.heart[$0] }; return (0..<24).map { h in d.isEmpty ? 0 : d.reduce(0) { $0 + Double($1.steps[(h * 12)..<(h * 12 + 12)].reduce(0) { $0 + Int($1) }) } / Double(d.count) } }
    private func whenTitle(_ a: Analysis, _ w: Words) -> String { let h = hours(a), k = h.indices.max { h[$0] < h[$1] } ?? 12; return "You move most around \(w.hour(Double(k * 60)))" }
}
/// Steps around a clock face.
struct HourClock: View {
    let steps: [Double], words: Words
    var body: some View {
        let top = max(steps.max() ?? 1, 1)
        Canvas { c, z in
            let mid = CGPoint(x: z.width / 2, y: z.height / 2), r0: CGFloat = 58, r1 = min(z.width, z.height) / 2 - 6
            for h in 0..<24 {
                let a0 = (Double(h) / 24) * 2 * .pi - .pi / 2 + 0.02, a1 = (Double(h + 1) / 24) * 2 * .pi - .pi / 2 - 0.02
                for (r, col) in [(r1, Ink.track), (r0 + (r1 - r0) * CGFloat(steps[h] / top), h >= 6 && h < 20 ? Tone.movement.mark : Color(0x2A4FC4, 0x5C95FF))] where r > r0 + 1 {
                    var p = Path(); p.addArc(center: mid, radius: r, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false); p.addArc(center: mid, radius: r0, startAngle: .radians(a1), endAngle: .radians(a0), clockwise: true); p.closeSubpath(); c.fill(p, with: .color(col))
                }
            }
            for h in [0, 6, 12, 18] { let a = Double(h) / 24 * 2 * .pi - .pi / 2; c.draw(Text(words.hour(Double(h * 60))).font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.axis), at: .init(x: mid.x + (r0 - 23) * cos(a), y: mid.y + (r0 - 14) * sin(a))) }
        }.frame(height: 250).accessibilityElement(children: .ignore).accessibilityLabel("Steps by hour of the day")
    }
}
