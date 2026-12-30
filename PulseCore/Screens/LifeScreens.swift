import SwiftUI
import Charts
import PulseEngine

// MARK: Weight

struct WeightView: View {
    @Environment(AppModel.self) private var m
    @State private var span = 90
    var body: some View {
        let a = m.a, w = a.words, t = a.today, raw = a.data.series(.weight, t - span, t), long = BodyMath.smooth(a.data.series(.weight, t - span - 30, t)), s = long.filter { $0.day >= t - span }
        SubjectPage(tone: .weight, title: "Weight") {
            if let l = s.last, raw.count >= 2 {
                HeroNumber(value: w.number(w.weightValue(l.value), 1), unit: "\(w.weightUnit), weekly average")
                HeroText(sentence(s, w))
                Segments(options: [(30, "Month"), (90, "3 months"), (365, "Year")], pick: $span, onField: true).padding(.vertical, 16)
                WeightChart(raw: raw, smooth: s, words: w, goal: m.records.weightGoal)
                HeroNote("Dots are single weigh-ins. Water and meals move them from day to day, so the line is what counts.")
            } else if let l = raw.last ?? a.data.latest(.weight, upTo: t) { HeroNumber(value: w.weight(l.value)); HeroText("One weigh-in so far. A second one starts the line.") }
            else { HeroTitle("No weight yet"); HeroText("Add one here, or use a scale that saves to Apple Health.") }
            Button("Add weight") { m.sheet = .addWeight }.buttonStyle(FieldButton()).padding(.top, 18)
        } cards: {
            let d = Dictionary(grouping: raw.suffix(60)) { $0.day.isWeekend }.mapValues { Stats.mean($0.map(\.value)) }
            if raw.count >= 28, let x = d[true], let y = d[false], abs(x - y) > 0.15 { Card(tone: .weight, icon: "calendar", label: "Weekends", title: "Usually \(w.weight(abs(x - y))) \(x > y ? "more" : "less") than on weekdays", note: "Mostly water and later meals. It evens out in the weekly average.") { EmptyView() } }
            if let f = a.data.latest(.bodyFat, upTo: t) { Card(tone: .weight, icon: "figure.arms.open", label: "Body fat", title: "\(w.number(f.value, 1))% on \(w.date(f.day))", note: "Scales guess this from a tiny current and can be off by a lot. Look at the direction over months.") { Spark(values: a.data.series(.bodyFat, t - 180, t).map(\.value), tone: .weight).frame(height: 52) } }
            Group_(title: "Goal", note: "A goal is only a line on the chart. Nothing nags you about it.") {
                if let g = m.records.weightGoal { Row(title: w.weight(g)) { Button("Remove") { m.change { $0.weightGoal = nil } }.foregroundStyle(Ink.act) } }
                Stepper { Row(title: m.records.weightGoal == nil ? "Set a goal" : "Change it") { EmptyView() } } onIncrement: { nudge(1) } onDecrement: { nudge(-1) }
            }
        }
    }
    private func nudge(_ k: Double) { let w = m.words, now = m.records.weightGoal ?? BodyMath.smooth(m.a.data.series(.weight, m.today - 30, m.today)).last?.value ?? 70; m.change { $0.weightGoal = max(30, w.kg((w.weightValue(now)).rounded() + (m.records.weightGoal == nil ? 0 : k))) } }
    private func sentence(_ s: [(day: Day, value: Double)], _ w: Words) -> String {
        guard let f = s.first, let l = s.last, l.day - f.day >= 14 else { return "A few more weigh-ins will show a direction." }
        let k = l.value - f.value; return abs(k) < 0.4 ? "Steady since \(w.date(f.day))." : "\(k > 0 ? "Up" : "Down") \(w.weight(abs(k))) since \(w.date(f.day))."
    }
}
struct AddWeightView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var v = 0.0
    @State private var at = Clock.now
    var body: some View {
        let w = m.words
        SheetFrame(title: "Weight", done: "Save", canDone: v > 0, action: save) {
            VStack(spacing: 18) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { Text(w.number(v, 1)).font(.system(size: 64, weight: .bold)).monospacedDigit().contentTransition(.numericText()); Text(w.weightUnit).font(.title2.weight(.semibold)).foregroundStyle(Ink.sub) }
                HStack(spacing: 10) { ForEach([-1, -0.1, 0.1, 1], id: \.self) { d in Button(d > 0 ? "+\(w.number(d, abs(d) < 1 ? 1 : 0))" : w.number(d, abs(d) < 1 ? 1 : 0)) { withAnimation(.snappy) { v = max(20, ((v + d) * 10).rounded() / 10) } }.buttonStyle(QuietButton()).buttonRepeatBehavior(.enabled).lineLimit(1).drawnText() } }
            }.padding(20).frame(maxWidth: .infinity).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
            Group_ { DatePicker("When", selection: $at, in: ...Date.now).frame(minHeight: 48) }
        }.onAppear { if v == 0 { v = (w.weightValue(m.a.data.latest(.weight, upTo: m.today)?.value ?? 70) * 10).rounded() / 10 } }.presentationDetents([.medium, .large])
    }
    private func save() { m.write(.weight, m.words.kg(v), at); m.say("Weight saved"); dismiss() }
}
extension AppModel {
    /// Kept in PulseCore, or saved to Apple Health when the person chose that.
    func write(_ k: Metric, _ v: Double, _ at: Date) {
        guard records.settings.saveToHealth, !isExample else { change { $0.entries.append(.init(metric: k, value: v, at: at)) }; return }
        Task { do { try await health.save(k, v, at); await readHealth() } catch { change { $0.entries.append(.init(metric: k, value: v, at: at)) } } }
    }
}

// MARK: Food and drinks

struct FoodView: View {
    @Environment(AppModel.self) private var m
    @State private var day: Day?
    var body: some View {
        let a = m.a, w = a.words, t = a.today, wk = days(t - 7, t - 1), d = day ?? (a.data[.energyIn, t] != nil && a.calendar.component(.hour, from: a.now) >= 19 ? t : t - 1), kcal = a.data[.energyIn, d]
        let p = a.data[.protein, d] ?? 0, c = a.data[.carbs, d] ?? 0, f = a.data[.fat, d] ?? 0, tot = 4 * p + 4 * c + 9 * f
        SubjectPage(tone: .food, title: "Food and drinks") {
            DayStepper(day: Binding { d } set: { day = $0 }, ink: .white) { w.when($0, today: t) }.padding(.bottom, 8)
            if let k = kcal {
                HeroNumber(value: w.number(k), unit: "calories eaten")
                HeroText(tot > 0 ? "What it was made of:" : "No detail on what it was made of.")
                if tot > 0 { SplitBar(parts: [.init(name: "Protein", amount: "\(w.number(p)) g", share: 4 * p / tot, color: Color(hex: 0xFFE07A)), .init(name: "Carbs", amount: "\(w.number(c)) g", share: 4 * c / tot, color: Color(hex: 0xCBE58B)), .init(name: "Fat", amount: "\(w.number(f)) g", share: 9 * f / tot, color: Color(hex: 0xFFB08A))]).padding(.top, 18) }
            } else { HeroTitle("Nothing written down"); HeroText("Food apps that save to Apple Health show up here. Or add a rough number yourself.") }
            Button("Add food or a drink") { m.sheet = .addFood }.buttonStyle(FieldButton()).padding(.top, 20)
        } cards: {
            let e = wk.compactMap { a.data[.energyIn, $0] }
            if e.count >= 3 { Card(tone: .food, icon: "chart.bar.fill", label: "Last 7 days", title: "About \(w.number((Stats.mean(e) / 10).rounded() * 10)) calories a day", note: "Days without an entry stay empty. They don’t count as zero.") { DayBars(bars: wk.map { .init(day: $0, value: a.data[.energyIn, $0]) }, tone: .food, words: w, low: nil, high: nil, today: t) { w.number($0) } } }
            let fib = wk.compactMap { a.data[.fiber, $0] }; if fib.count >= 3 { let x = Stats.mean(fib); Card(tone: .food, icon: "leaf.fill", label: "Fiber", title: "\(w.number(x)) g a day", note: "US guidance is about 25 g a day for most women and 38 g for most men. Beans, oats, berries and vegetables add the most.") { RangeBar(low: 25, high: 38, value: x, tone: .food, span: 0...50) } }
            let wa = a.data[.water, d], ca = a.data[.caffeine, d], al = a.data[.alcohol, d]
            Group_(title: "Drinks, \(w.when(d, today: t).lowercased() == "today" || w.when(d, today: t) == "Yesterday" ? w.when(d, today: t).lowercased() : w.when(d, today: t))") {
                Row(icon: "drop.fill", tint: Tone.movement.mark, title: "Water") { Text(wa.map { w.water($0) } ?? "Not written down").foregroundStyle(wa == nil ? Ink.sub : Ink.main).font(.headline) }
                Row(icon: "cup.and.saucer.fill", tint: Tone.energy.text, title: "Caffeine", detail: ca.map { $0 >= 95 ? "About \(w.count(Int(($0 / 95).rounded()), "cup")) of coffee" : "Less than a cup of coffee" }) { Text(ca.map { "\(w.number($0)) mg" } ?? "Not written down").foregroundStyle(ca == nil ? Ink.sub : Ink.main).font(.headline) }
                Row(icon: "wineglass.fill", tint: Tone.heart.text, title: "Alcohol") { Text(al.map { w.count(Int($0.rounded()), "drink") } ?? "Not written down").foregroundStyle(al == nil ? Ink.sub : Ink.main).font(.headline) }
            }
            let own = m.records.entries.filter { Day($0.at, a.calendar) == d && ![.weight, .mindful].contains($0.metric) }
            if !own.isEmpty { Group_(title: "What you added") { ForEach(own) { x in Row(title: AddFoodView.name(x.metric), detail: w.time(x.at)) { HStack(spacing: 10) { Text(AddFoodView.amount(x.metric, x.value, w)).font(.headline); Button { m.change { $0.entries.removeAll { $0.id == x.id } } } label: { Image(systemName: "trash").foregroundStyle(Ink.axis).frame(width: 40, height: 40) }.accessibilityLabel("Delete") } } } } }
        }
    }
}
struct AddFoodView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var kind = Metric.water
    @State private var text = ""
    @State private var at = Clock.now
    static let kinds: [Metric] = [.water, .caffeine, .alcohol, .energyIn, .protein, .carbs, .fat, .fiber]
    static func name(_ k: Metric) -> String { switch k { case .water: "Water"; case .caffeine: "Caffeine"; case .alcohol: "Alcohol"; case .energyIn: "Calories"; case .protein: "Protein"; case .carbs: "Carbs"; case .fat: "Fat"; case .fiber: "Fiber"; default: "" } }
    static func amount(_ k: Metric, _ v: Double, _ w: Words) -> String { switch k { case .water: w.water(v); case .caffeine: "\(w.number(v)) mg"; case .alcohol: w.count(Int(v), "drink"); case .energyIn: "\(w.number(v)) calories"; default: "\(w.number(v)) g" } }
    private var quick: [(String, Double)] {
        let us = !m.words.metric
        switch kind { case .water: return us ? [("8 oz", 236.6), ("12 oz", 354.9), ("16 oz", 473.2), ("24 oz", 709.8)] : [("200 ml", 200), ("300 ml", 300), ("500 ml", 500), ("750 ml", 750)]
        case .caffeine: return [("Coffee", 95), ("Espresso", 63), ("Black tea", 47), ("Green tea", 28), ("Cola", 33), ("Energy drink", 80)]
        case .alcohol: return [("1 drink", 1), ("2 drinks", 2), ("3 drinks", 3)]
        case .energyIn: return [("Snack, 200", 200), ("Light meal, 400", 400), ("Meal, 600", 600), ("Big meal, 900", 900)]
        default: return [("5 g", 5), ("10 g", 10), ("20 g", 20), ("40 g", 40)] }
    }
    var body: some View {
        SheetFrame(title: "Add food or a drink", done: "Save", canDone: typed != nil) { if let v = typed { save(v) } } content: {
            FlowLayout { ForEach(Self.kinds, id: \.self) { k in Button { kind = k; text = "" } label: { Pill(text: Self.name(k), on: kind == k, tone: .food) }.buttonStyle(.plain) } }
            Text("Tap to add").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) { ForEach(quick, id: \.0) { n, v in Button(n) { save(v) }.buttonStyle(QuietButton()).accessibilityIdentifier("quick-\(n)") } }
            Group_ {
                Row(title: "Or type it", stacks: true) { HStack(spacing: 6) { TextField("0", text: $text).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.headline).frame(width: 90); Text(unit).foregroundStyle(Ink.sub) } }
                DatePicker("When", selection: $at, in: ...Date.now).frame(minHeight: 48)
            }
        }
    }
    private var unit: String { switch kind { case .water: m.words.metric ? "ml" : "oz"; case .caffeine: "mg"; case .alcohol: "drinks"; case .energyIn: "calories"; default: "g" } }
    private var typed: Double? { Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 && $0 < 20_000 ? (kind == .water && !m.words.metric ? $0 * 29.5735 : $0) : nil } }
    private func save(_ v: Double) { m.write(kind, v, at); m.say("\(Self.name(kind)) added"); dismiss() }
}

// MARK: Cycle

struct CycleView: View {
    @Environment(AppModel.self) private var m
    @State private var editing = false
    var body: some View {
        let a = m.a, w = a.words, t = a.today, b = a.cycle, n = b.dayOfCycle(t), x = b.next(after: t), ph = b.phase(t)
        SubjectPage(tone: .cycle, title: "Cycle") {
            if b.periods.isEmpty { HeroTitle("Add your last period"); HeroText("After three periods, PulseCore can say when the next one is likely.") }
            else {
                HeroTitle(title(n, ph, x, t, w)); HeroText(x.map { "It could start any day from \(w.date($0.from)) to \(w.date($0.to))." } ?? "After a few cycles this shows when the next one is likely.")
                if n != nil { CycleRing(book: b, today: t, words: w).padding(.top, 16)
                    if !b.hormonal, b.usualLength != nil { Legend(items: [.init(CycleRing.colors[.period]!, "Period"), .init(CycleRing.colors[.before]!, "After it"), .init(CycleRing.colors[.middle]!, "Around the middle"), .init(CycleRing.colors[.after]!, "Second half")]).foregroundStyle(.white).environment(\.colorScheme, .dark).padding(.top, 10) } }
            }
            Button(b.flow[t].map { $0 != .none } == true ? "Change today" : "Add a period") { editing = true }.buttonStyle(FieldButton()).padding(.top, 18).accessibilityIdentifier("addPeriod")
        } cards: {
            if b.lengths.count >= 3, let l = b.usualLength { Card(tone: .cycle, icon: "ruler.fill", label: "Your last cycles", title: b.varies.map { $0 <= 7 ? "Usually \(w.number(l)) days, give or take \(max(1, ($0 + 1) / 2))" : "They vary by \($0) days" }, note: "Counted from the first day of one period to the first day of the next. Between 21 and 35 days is common.") { CycleRows(book: b, words: w) } }
            if !b.hormonal, m.records.follows(.heart) {
                let h = b.averages({ a.data[.restingHeart, $0] }, upTo: t), tp = b.averages({ a.data[.wristTemp, $0] }, upTo: t)
                if h.count == 4, let hi = h.max(by: { $0.value < $1.value }), let lo = h.min(by: { $0.value < $1.value }), hi.value - lo.value >= 1 {
                    Card(tone: .heart, icon: "heart.fill", label: "Your heart through the cycle", title: "Highest \(name(hi.phase))", note: tp.count == 4 && (tp.last!.value - tp[1].value) > 0.1 ? "Your wrist is also a little warmer in the second half. Both are common, and PulseCore allows for them in your recovery." : "This is common, and PulseCore allows for it in your recovery.") {
                        HStack(alignment: .bottom, spacing: 10) { ForEach(h) { p in VStack(spacing: 6) { Text(w.number(p.value, 1)).font(.headline).foregroundStyle(Ink.main); RoundedRectangle(cornerRadius: 11, style: .continuous).fill(CycleRing.colors[p.phase]!.gradient).frame(height: 34 + 86 * CGFloat((p.value - lo.value) / max(0.1, hi.value - lo.value))); Text(["Period", "After it", "Middle", "Second half"][p.phase.rawValue]).font(.caption.weight(.medium)).foregroundStyle(Ink.sub).lineLimit(1).minimumScaleFactor(0.7) }.frame(maxWidth: .infinity).accessibilityElement(children: .combine) } }.frame(height: 170, alignment: .bottom)
                    }
                }
            }
            Group_(note: "These dates are estimates. Don’t use them to prevent or plan a pregnancy.") {
                Toggle(isOn: Binding { m.records.cycle.hormonalBirthControl } set: { v in m.change { $0.cycle.hormonalBirthControl = v } }) { Row(title: "I use hormonal birth control", detail: "Then the parts of the cycle don’t apply and are hidden") { EmptyView() } }.tint(Tone.cycle.mark)
                NavigationLink(value: Route.pregnancy) { Row(title: "I’m pregnant or just had a baby") }.buttonStyle(.plain).simultaneousGesture(TapGesture().onEnded { m.change { $0.settings.follows.insert(.pregnancy) } })
            }
        }.sheet(isPresented: $editing) { PeriodSheet() }
    }
    private func name(_ p: CycleBook.Phase) -> String { switch p { case .period: "during your period"; case .before: "in the days after it"; case .middle: "around the middle"; case .after: "in the second half" } }
    private func title(_ n: Int?, _ p: CycleBook.Phase?, _ x: CycleBook.Next?, _ t: Day, _ w: Words) -> String {
        if p == .period { return "Day \(n ?? 1) of your period" }
        guard let x else { return n.map { "Day \($0) of your cycle" } ?? "Your last period was a while ago" }
        return x.likely < t ? "Your period may start any day" : "Next period likely around \(w.date(x.likely))"
    }
}
/// Tap days on a small calendar.
struct PeriodSheet: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var pick: [Day: Flow] = [:]
    @State private var kind = Flow.medium
    @State private var month: Day?
    var body: some View {
        let t = m.today, mo = month ?? t.monthStart, first = mo.weekStart, last = mo.nextMonthStart - 1
        SheetFrame(title: "Your period", done: "Save", action: save) {
            Text("Choose how it was, then tap the days.").font(.callout).foregroundStyle(Ink.sub)
            FlowLayout { ForEach([Flow.light, .medium, .heavy, .spotting, .none], id: \.self) { f in Button { kind = f } label: { Pill(text: word(f), on: kind == f, tone: .cycle) }.buttonStyle(.plain) } }
            VStack(spacing: 12) {
                HStack { arrow("chevron.left", "Earlier") { month = (mo - 1).monthStart }; Text("\(Words.months[mo.month - 1]) \(String(mo.year))").font(.headline).frame(maxWidth: .infinity); arrow("chevron.right", "Later") { month = mo.nextMonthStart }.opacity(last >= t ? 0 : 1).disabled(last >= t) }
                HStack { ForEach(0..<7, id: \.self) { Text(Words.weekdays[$0].prefix(1)).font(.caption.weight(.semibold)).foregroundStyle(Ink.axis).frame(maxWidth: .infinity) } }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) { ForEach(days(first, last), id: \.self) { d in
                    let f = pick[d] ?? m.a.cycle.flow[d] ?? .none, on = f != .none
                    if d < mo { Color.clear.frame(height: 44) } else {
                        Button { pick[d] = on && f == kind ? Flow.none : kind } label: { Text("\(d.ymd.day)").font(.body.weight(d == t ? .bold : .medium)).foregroundStyle(d > t ? Ink.axis.opacity(0.5) : on ? .white : Ink.main).frame(maxWidth: .infinity, minHeight: 44).background(on ? AnyShapeStyle(Tone.cycle.mark.opacity([Flow.light: 0.6, .spotting: 0.4, .medium: 0.85, .some: 0.85][f] ?? 1)) : AnyShapeStyle(Ink.track.opacity(d == t ? 1 : 0)), in: .circle) }.buttonStyle(.plain).disabled(d > t).accessibilityLabel("\(m.words.date(d)), \(word(f))").accessibilityIdentifier("day-\(d.ymd.day)")
                    }
                } }
            }.padding(16).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
        }
    }
    private func arrow(_ s: String, _ l: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: s).font(.headline).frame(width: 44, height: 40) }.accessibilityLabel(l).tint(Ink.main) }
    private func word(_ f: Flow) -> String { switch f { case .none: "Nothing"; case .light: "Light"; case .medium: "Medium"; case .heavy: "Heavy"; case .some: "Period"; case .spotting: "Spotting" } }
    private func save() { m.change { r in for (d, f) in pick { r.cycle.flow[d] = f } }; if !pick.isEmpty { m.say("Saved") }; dismiss() }
}

// MARK: Pregnancy and after

struct PregnancyView: View {
    @Environment(AppModel.self) private var m
    @State private var due = Clock.now.addingTimeInterval(180 * 86_400)
    @State private var born = Clock.now
    @State private var asking = false
    @State private var ending = false
    var body: some View {
        let a = m.a, w = a.words, t = a.today, p = m.records.pregnancy
        SubjectPage(tone: .pregnancy, title: p?.born == nil ? "Pregnancy" : "After birth") {
            if let p, let s = p.since(t) {
                HeroNumber(value: "Week \(s / 7 + 1)", unit: "after birth")
                HeroText(s < 84 ? "These weeks are for healing and getting to know each other. Nothing here compares you with before." : "Your body is still settling. Go at your own speed.")
                sleepPieces(a, w, t).padding(.top, 18)
            } else if let p, let l = p.along(t) {
                HeroNumber(value: w.count(l.weeks, "week"), unit: l.days == 0 ? nil : "and \(w.count(l.days, "day"))")
                HeroText(p.due > t ? "\(w.count(p.due - t, "day")) until your due date, \(w.date(p.due)). Most babies come a week or two before or after." : "Your due date was \(w.date(p.due)). Your care team will tell you what comes next.")
                WeekPath(weeks: l.weeks, day: l.days).padding(.top, 20)
                HeroNote("Each square is one week. Weeks 1 to 13 are the first part, 14 to 27 the second, 28 on the third.")
            } else {
                HeroTitle("When is your due date?"); HeroText("It is only used to count the weeks. You can change or remove it at any time.")
                DatePicker("Due date", selection: $due, in: Date.now.addingTimeInterval(-20 * 86_400)...Date.now.addingTimeInterval(285 * 86_400), displayedComponents: .date).datePickerStyle(.compact).environment(\.colorScheme, .dark).padding(.top, 16)
                Button("Save") { m.change { $0.pregnancy = .init(due: Day(due, m.calendar)) } }.buttonStyle(FieldButton()).padding(.top, 16)
                Button("My baby is already here") { asking = true }.font(.headline).padding(.top, 16)
            }
        } cards: {
            if let p {
                if p.born == nil {
                    let h = a.data.series(.restingHeart, t - 200, t); if h.count >= 60 { let o = Stats.mean(h.prefix(20).map(\.value)), n = Stats.mean(h.suffix(14).map(\.value)); Card(tone: .heart, icon: "heart.fill", label: "Resting heart rate", title: n - o >= 2 ? "\(w.number(n - o)) beats higher than at the start" : "About the same as at the start", note: "Your heart moves more blood in these months, so it is expected to beat faster.") { Spark(values: stride(from: 0, to: h.count, by: 5).map { i in Stats.mean(h[i..<min(h.count, i + 5)].map(\.value)) }, tone: .heart).frame(height: 64) } }
                    let s = a.sleep.recent(14, upTo: t); if s.count >= 7 { Card(tone: .sleep, icon: "moon.stars.fill", label: "Sleep, last 2 weeks", title: "\(w.hm(Stats.mean(s.map(\.asleep)))) a night, awake \(w.hm(Stats.mean(s.map { $0.main.awake })))", note: "Waking more often is common in the last months.", to: .sleep(t)) { EmptyView() } }
                    Card(tone: .pregnancy, icon: "pause.circle.fill", label: "What is switched off", title: "Recovery and stress are paused, and so are warnings", note: "Your heart and temperature change on purpose now. Scores made for other times would only worry you.") { EmptyView() }
                } else {
                    Card(tone: .pregnancy, icon: "arrow.clockwise.circle.fill", label: "A fresh start", title: "Your usual ranges start again from the birth", note: "They need about two months to settle. Until then, PulseCore says less and compares nothing with before.") { EmptyView() }
                    Card(tone: .pregnancy, icon: "bubble.left.and.text.bubble.right.fill", label: "How you feel", title: "Low mood after birth is common, and help works", note: "If you feel low, very worried or not like yourself for two weeks or more, tell your doctor or midwife. In the US you can call or text 1-833-852-6262, the National Maternal Mental Health Hotline, at any hour.") { EmptyView() }
                    Group_ { Toggle("I’m breastfeeding", isOn: Binding { p.feeding } set: { v in m.change { $0.pregnancy?.feeding = v } }).tint(Tone.pregnancy.mark).frame(minHeight: 48) }
                }
                Card(tone: .pregnancy, icon: "phone.fill", label: "When to call", title: "Call your care team right away for", note: p.born == nil ? "Heavy bleeding, a bad headache that won’t go, trouble seeing, a very swollen face or hands, strong belly pain, a fever, or your baby moving less." : "Heavy bleeding, chest pain, trouble breathing, a bad headache that won’t go, a fever, a red and painful leg, or thoughts of hurting yourself or your baby. In an emergency call your local emergency number.") { EmptyView() }
                Group_ {
                    if p.born == nil { Button { asking = true } label: { Row(title: "My baby is here") }.buttonStyle(.plain); DatePicker("Due date", selection: Binding { p.due.date(m.calendar) } set: { v in m.change { $0.pregnancy?.due = Day(v, m.calendar) } }, displayedComponents: .date).frame(minHeight: 48) }
                    Button("Stop following this") { ending = true }.frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).foregroundStyle(Ink.main)
                }
            }
        }
        .sheet(isPresented: $asking) { SheetFrame(title: "When was your baby born?", done: "Save") { let d = Day(born, m.calendar); m.change { r in r.pregnancy = .init(due: r.pregnancy?.due ?? d, born: d); r.freshStart = d }; asking = false } content: { DatePicker("Birthday", selection: $born, in: ...Date.now, displayedComponents: .date).datePickerStyle(.graphical) } }
        .confirmationDialog("Stop following pregnancy?", isPresented: $ending, titleVisibility: .visible) { Button("Stop and remove the dates") { m.change { $0.pregnancy = nil; $0.settings.follows.remove(.pregnancy) }; if !m.paths[m.tab, default: []].isEmpty { m.paths[m.tab]!.removeLast() } } } message: { Text("The rest of your data stays. Recovery comes back once there are enough nights.") }
    }
    @ViewBuilder private func sleepPieces(_ a: Analysis, _ w: Words, _ t: Day) -> some View {
        let n = days(t - 6, t).compactMap { a.sleep[$0] }
        if n.count >= 3 {
            VStack(alignment: .leading, spacing: 10) {
                Text("Sleep in 24 hours, naps counted").font(.headline)
                ForEach(n) { x in HStack(spacing: 10) { Text(w.shortWeekday(x.day)).font(.subheadline.weight(.medium)).frame(width: 40, alignment: .leading).drawnText()
                    GeometryReader { g in HStack(spacing: 3) { ForEach(Array(([x.main] + x.naps).enumerated()), id: \.offset) { i, s in RoundedRectangle(cornerRadius: 7, style: .continuous).fill(i == 0 ? .white : Color(hex: 0xFFD9A0)).frame(width: max(6, g.size.width * CGFloat(s.asleep / 660))) } } }.frame(height: 22)
                    Text(w.hm(x.asleepWithNaps)).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8).frame(width: 74, alignment: .trailing).drawnText() }.accessibilityElement(children: .combine) }
            }
        }
    }
}

// MARK: Menopause

struct MenopauseView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, x = m.records.menopause, wk = x.flashes.filter { Day($0.at, a.calendar) > t - 7 }.count, before = (1...7).map { k in x.flashes.filter { let d = t - Day($0.at, a.calendar); return d >= 7 * k && d < 7 * k + 7 }.count }, old = before.contains { $0 > 0 }
        SubjectPage(tone: .menopause, title: "Menopause") {
            HeroNumber(value: "\(wk)", unit: wk == 1 ? "hot flash in 7 days" : "hot flashes in 7 days")
            HeroText(!old ? "Add one when it happens. After a few weeks you’ll see when they come." : trend(Double(wk), Stats.mean(before.map(Double.init))))
            if !x.flashes.isEmpty { FlashMap(flashes: x.flashes, today: t, cal: a.calendar, words: w).padding(.top, 16); Legend(items: [.init(Color(hex: 0xFFE07A), "Day"), .init(Color(hex: 0x9CC9FF), "Night")]).environment(\.colorScheme, .dark).padding(.top, 10); HeroNote("Each column is a week. A bigger dot means more of them around that time.") }
            Button("Add a hot flash") { m.sheet = .flash }.buttonStyle(FieldButton()).padding(.top, 18).accessibilityIdentifier("addFlash")
        } cards: {
            if let s = x.therapySince, t - s >= 28 {
                let a1 = x.flashes.filter { let d = Day($0.at, a.calendar); return d >= s - 42 && d < s }.count, b1 = x.flashes.filter { Day($0.at, a.calendar) >= t - 27 }.count, wa = Double(a1) / 6, wb = Double(b1) / 4
                if a1 >= 6 { Card(tone: .menopause, icon: "calendar.badge.checkmark", label: "Since you started hormone therapy", title: wb < wa * 0.8 ? "Fewer hot flashes than before" : wb > wa * 1.2 ? "More hot flashes than before" : "About as many as before", note: "\(w.number(wa)) a week before, \(w.number(wb)) a week in the last four weeks. Other things may have changed too, so talk it over with your doctor.") { pair(wa, wb, w, w.date(s)) } }
            }
            let nights = Set(x.flashes.filter(\.night).map { Day($0.at, a.calendar) }), n = a.sleep.recent(60, upTo: t), hot = n.filter { nights.contains($0.day) }.map { $0.main.awake }, cool = n.filter { !nights.contains($0.day) }.map { $0.main.awake }
            if hot.count >= 5, cool.count >= 5 { let d = Stats.mean(hot) - Stats.mean(cool); Card(tone: .sleep, icon: "moon.zzz.fill", label: "Nights with a hot flash", title: d >= 4 ? "You were awake \(w.number(d)) minutes longer" : "You slept about as well as on other nights", note: "Compared over your last \(hot.count + cool.count) nights.", to: .sleepTime) { EmptyView() } }
            Card(tone: .menopause, icon: "stethoscope", label: "Good to know", title: "Bleeding after a year without a period needs a check", note: "It is often harmless, but tell your doctor about it soon.") { EmptyView() }
            Group_(title: "About you", note: "PulseCore doesn’t work out where you are. Only you and your doctor can say.") {
                Row(title: "Where you are", stacks: true) { Picker("Where you are", selection: Binding { x.stage } set: { v in m.change { $0.menopause.stage = v } }) { Text("Not sure").tag(MenopauseStage.notSure); Text("Periods still regular").tag(MenopauseStage.before); Text("Periods changing").tag(MenopauseStage.during); Text("A year without").tag(MenopauseStage.after) }.labelsHidden().tint(Ink.act) }
                Toggle("Hormone therapy", isOn: Binding { x.therapySince != nil } set: { v in m.change { $0.menopause.therapySince = v ? m.today : nil } }).tint(Tone.menopause.mark).frame(minHeight: 48)
                if let s = x.therapySince { DatePicker("Since", selection: Binding { s.date(m.calendar) } set: { v in m.change { $0.menopause.therapySince = Day(v, m.calendar) } }, in: ...m.now, displayedComponents: .date).frame(minHeight: 48) }
            }
        }
    }
    private func trend(_ n: Double, _ u: Double) -> String { abs(n - u) <= max(2, u * 0.25) ? "About as many as in the weeks before." : n < u ? "Fewer than in the weeks before." : "More than in the weeks before." }
    private func pair(_ a: Double, _ b: Double, _ w: Words, _ d: String) -> some View { let top = max(a, b, 1); return VStack(spacing: 10) { ForEach([("Before", a, Tone.menopause.soft), ("Now", b, Tone.menopause.mark)], id: \.0) { n, v, c in HStack(spacing: 10) { Text(n).font(.subheadline.weight(.medium)).foregroundStyle(Ink.sub).lineLimit(1).minimumScaleFactor(0.8).frame(width: 60, alignment: .leading); GeometryReader { g in Capsule().fill(c.gradient).frame(width: max(12, g.size.width * CGFloat(v / top))) }.frame(height: 22); Text(w.number(v)).font(.headline).foregroundStyle(Ink.main).frame(width: 34, alignment: .trailing) } } }.drawnText().accessibilityHidden(true) }
}
struct AddFlashView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var strength = 2
    @State private var at = Clock.now
    var body: some View {
        SheetFrame(title: "Hot flash", done: "Save", action: save) {
            Text("How strong was it?").font(.headline)
            Segments(options: [(1, "Mild"), (2, "Medium"), (3, "Strong")], pick: $strength)
            Group_ { DatePicker("When", selection: $at, in: ...Date.now).frame(minHeight: 48) }
        }.presentationDetents([.medium]).onAppear { at = m.now }
    }
    private func save() { let d = Day(at, m.calendar), night = [d, d + 1].contains { k in m.a.sleep[k].map { at >= $0.main.start && at <= $0.main.end } ?? false } || m.calendar.component(.hour, from: at) < 6; m.change { $0.menopause.flashes.append(.init(at: at, strength: strength, night: night)) }; m.say("Saved"); dismiss() }
}

// MARK: Medicines

struct MedicinesView: View {
    @Environment(AppModel.self) private var m
    @State private var adding = false
    var body: some View {
        let a = m.a, w = a.words, t = a.today, now = m.records.medicines.filter { $0.to == nil }, old = m.records.medicines.filter { $0.to != nil }, taken = m.records.taken[t] ?? []
        SubjectPage(tone: .labs, title: "Medicines") {
            let doses = now.flatMap { x in x.times.map { (x, $0) } }.sorted { $0.1 < $1.1 }
            HeroTitle(now.isEmpty ? "Nothing added yet" : doses.isEmpty ? "Taken when needed" : doses.allSatisfy { taken.contains(key($0.0, $0.1)) } ? "All done for today" : "\(w.count(doses.filter { !taken.contains(key($0.0, $0.1)) }.count, "thing")) left today")
            HeroText(now.isEmpty ? "Keep a simple list of what you take. It also helps at the doctor’s." : "Tap one when you’ve taken it.")
            VStack(spacing: 10) { ForEach(Array(doses.enumerated()), id: \.offset) { _, q in let x = q.0, at = q.1, on = taken.contains(key(x, at)); Button { m.change { var s = $0.taken[t] ?? []; if on { s.remove(key(x, at)) } else { s.insert(key(x, at)) }; $0.taken[t] = s } } label: { HStack(spacing: 14) { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2); VStack(alignment: .leading) { Text(x.name).font(.headline); Text([w.clock(Double(at)), x.amount].filter { !$0.isEmpty }.joined(separator: ", ")).font(.subheadline).opacity(0.88) }; Spacer() }.padding(16).background(.white.opacity(on ? 0.26 : 0.14), in: .rect(cornerRadius: 20, style: .continuous)) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []) } }.padding(.top, doses.isEmpty ? 0 : 18)
            Button("Add a medicine") { adding = true }.buttonStyle(FieldButton()).padding(.top, 18).accessibilityIdentifier("addMedicine")
        } cards: {
            if !now.isEmpty { Group_(title: "What you take") { ForEach(now) { x in Row(icon: x.supplement ? "leaf.fill" : "pills.fill", tint: Tone.labs.text, title: x.name, detail: "Since \(x.from.year == t.year ? w.date(x.from) : w.dateYear(x.from))") { Menu { Button("I stopped taking this") { m.change { r in if let i = r.medicines.firstIndex(where: { $0.id == x.id }) { r.medicines[i].to = t } } }; Button("Delete", role: .destructive) { m.change { $0.medicines.removeAll { $0.id == x.id } } } } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }.accessibilityLabel("Change \(x.name)") } } } }
            if !old.isEmpty { Group_(title: "Before") { ForEach(old) { x in Row(title: x.name, detail: "Until \(w.dateYear(x.to!))") { EmptyView() } } } }
            Card(tone: .labs, icon: "info.circle.fill", label: "Good to know", title: "PulseCore doesn’t check if medicines go together", note: "Some change your heart rate or sleep, which can shift your usual ranges. Ask your pharmacist about anything new.") { EmptyView() }
        }.sheet(isPresented: $adding) { AddMedicineView() }
    }
    private func key(_ x: Medicine, _ t: Int) -> String { "\(x.id.uuidString)@\(t)" }
}
struct AddMedicineView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var amount = ""
    @State private var times: [Date] = [Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: .now)!]
    @State private var supplement = false
    @State private var from = Clock.now
    var body: some View {
        SheetFrame(title: "Add a medicine", done: "Save", canDone: !name.trimmingCharacters(in: .whitespaces).isEmpty, action: save) {
            Group_ {
                TextField("Name", text: $name).frame(minHeight: 48).accessibilityIdentifier("medicineName")
                TextField("How much, such as 1 tablet", text: $amount).frame(minHeight: 48)
                Toggle("Vitamin or supplement", isOn: $supplement).tint(Tone.labs.mark).frame(minHeight: 48)
                DatePicker("Since", selection: $from, in: ...Date.now, displayedComponents: .date).frame(minHeight: 48)
            }
            Group_(title: "When you take it", note: "Leave this empty if you only take it when needed.") {
                ForEach(times.indices, id: \.self) { i in HStack { DatePicker("Time \(i + 1)", selection: $times[i], displayedComponents: .hourAndMinute); Button { times.remove(at: i) } label: { Image(systemName: "minus.circle.fill").foregroundStyle(Ink.axis).frame(width: 40, height: 44) }.accessibilityLabel("Remove time \(i + 1)") } }
                Button("Add a time") { times.append(Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: .now)!) }.frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).foregroundStyle(Ink.act)
            }
        }
    }
    private func save() { m.change { $0.medicines.append(.init(name: name.trimmingCharacters(in: .whitespaces), amount: amount, times: times.map { m.calendar.minuteOfDay($0) }.sorted(), supplement: supplement, from: Day(from, m.calendar))) }; m.say("\(name) added"); dismiss() }
}
