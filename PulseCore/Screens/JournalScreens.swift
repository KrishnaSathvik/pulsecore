import SwiftUI
import Charts
import PulseEngine

struct JournalView: View {
    @Environment(AppModel.self) private var m
    @State private var month: Day?
    var body: some View {
        let a = m.a, w = a.words, t = a.today, ask = m.isEvening || !m.checkIn(t - 1).isEmpty ? t : t - 1, c = m.checkIn(ask), clear = m.clearPatterns
        PlainPage(title: "Journal", wash: .pattern, large: true) {
            Tip(id: "journal", text: "Tap in how your day was. After about three weeks PulseCore shows what goes with your better days and nights.")
            VStack(alignment: .leading, spacing: 6) {
                Text(ask == t ? "How is today?" : "How was yesterday?").font(.title2.weight(.bold))
                Text(c.isEmpty ? "Takes less than a minute. Skip anything you like." : c.habits.isEmpty ? "Saved. You can add what you did." : "Saved. You can still change it.").font(.callout).opacity(0.88)
                Button(c.isEmpty ? "Check in" : c.habits.isEmpty ? "Add more" : "Change it") { m.sheet = .checkIn(ask) }.buttonStyle(FieldButton()).padding(.top, 12).accessibilityIdentifier("checkIn")
            }.foregroundStyle(.white).padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tone.pattern.field, in: .rect(cornerRadius: 26, style: .continuous))
            FeelMonth(month: Binding { month ?? t.monthStart } set: { month = $0 })
            if let p = clear.first {
                Card(tone: .pattern, icon: "sparkle.magnifyingglass", label: "Patterns", trailing: clear.count > 1 ? "\(clear.count) found" : nil, title: w.patternTitle(p, a.habit(p.habit)), to: .patterns) { TwoBars(p: p, words: w, habit: a.habit(p.habit)) }
            } else {
                Card(tone: .pattern, icon: "sparkle.magnifyingglass", label: "Patterns", title: "What goes with better days?", note: "PulseCore looks for links between what you do and how you sleep and feel. It needs at least 10 days with a habit and 10 without.", to: .patterns) { EmptyView() }
            }
            if let x = m.runningTrial() {
                Card(tone: .pattern, icon: "flask.fill", label: "You’re trying this", title: "\(x.habitName), day \(min(x.plan.count, t - x.start + 1)) of \(x.plan.count)", to: .trial(x.id)) { PlanDots(plan: x.plan, done: Dictionary(uniqueKeysWithValues: x.did.map { ($0.key - x.start, $0.value) }), today: t - x.start) }
            } else { Card(tone: .pattern, icon: "flask.fill", label: "Try it for 2 weeks", title: "Find out if something really helps you", note: "Do it on half of the next 14 days, then compare.", to: .trials) { EmptyView() } }
            Group_ {
                if m.runningTrial() != nil { NavigationLink(value: Route.trials) { Row(icon: "flask.fill", tint: Tone.pattern.text, title: "What you tried before") }.buttonStyle(.plain) }
                NavigationLink(value: Route.habits) { Row(icon: "checklist", tint: Tone.pattern.text, title: "Edit check-in", detail: "\(w.count(m.records.habits.filter(\.on).count, "thing")) in your check-in") }.buttonStyle(.plain).accessibilityIdentifier("habits")
                NavigationLink(value: Route.goals) { Row(icon: "target", tint: Tone.pattern.text, title: "Goals", detail: m.records.goals.isEmpty ? "Only if you want one" : "\(w.count(m.records.goals.filter { !$0.paused }.count, "goal")) this week") }.buttonStyle(.plain)
            }
        }
    }
}
/// How each day felt, as a month of small suns and clouds. Tap a day to open it.
struct FeelMonth: View {
    @Environment(AppModel.self) private var m
    @Binding var month: Day
    static func color(_ f: Feeling) -> Color { switch f { case .good: Ink.mid; case .okay: Tone.pattern.soft; case .rough: Color(0x5A7794, 0x4B6580) } }
    static func symbol(_ f: Feeling) -> String { switch f { case .good: "sun.max.fill"; case .okay: "cloud.sun.fill"; case .rough: "cloud.rain.fill" } }
    static func word(_ f: Feeling) -> String { switch f { case .good: "Good"; case .okay: "Okay"; case .rough: "Rough" } }
    var body: some View {
        let t = m.today, last = month.nextMonthStart - 1, all = days(month, min(last, t)).compactMap { m.checkIn($0).feeling }, good = all.filter { $0 == .good }.count
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) { Text("\(Words.months[month.month - 1]) \(String(month.year))").font(.subheadline.weight(.semibold)).foregroundStyle(Tone.pattern.text); Text(all.isEmpty ? "No check-ins yet" : "\(good) good \(good == 1 ? "day" : "days") out of \(all.count)").font(.title3.weight(.semibold)) }
                Spacer()
                step("chevron.left", "Earlier month") { month = (month - 1).monthStart }; step("chevron.right", "Later month") { month = month.nextMonthStart }.opacity(last >= t ? 0.25 : 1).disabled(last >= t)
            }
            HStack(spacing: 5) { ForEach(0..<7, id: \.self) { Text(Words.weekdays[$0].prefix(3)).font(.caption2.weight(.semibold)).foregroundStyle(Ink.axis).frame(maxWidth: .infinity) } }.dynamicTypeSize(...DynamicTypeSize.large)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 5) {
                ForEach(days(month.weekStart, last), id: \.self) { d in
                    if d < month { Color.clear.frame(height: 46) } else {
                        let f = m.checkIn(d).feeling
                        NavigationLink(value: Route.day(d)) {
                            VStack(spacing: 1) { if let f { Image(systemName: Self.symbol(f)).font(.system(size: 15, weight: .semibold)) }; Text("\(d.ymd.day)").font(.system(size: f == nil ? 15 : 11, weight: .semibold)) }
                                .foregroundStyle(f == .rough ? .white : f == nil ? (d > t ? Ink.axis.opacity(0.45) : Ink.sub) : Color(hex: 0x1C2733)).frame(maxWidth: .infinity, minHeight: 46)
                                .background(f.map { AnyShapeStyle(Self.color($0).gradient) } ?? AnyShapeStyle(d > t ? .clear : Ink.track), in: .rect(cornerRadius: 13, style: .continuous))
                                .overlay { if d == t { RoundedRectangle(cornerRadius: 14.5, style: .continuous).strokeBorder(Ink.main, lineWidth: 1.8).padding(-1.5) } }
                        }.buttonStyle(.plain).disabled(d > t).accessibilityLabel("\(m.words.weekday(d)), \(m.words.date(d))" + (f.map { ", \(Self.word($0))" } ?? ", no check-in"))
                    }
                }
            }
            Text("Tap a day to see all of it.").font(.subheadline).foregroundStyle(Ink.sub)
        }.padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
    }
    private func step(_ s: String, _ l: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: s).font(.subheadline.weight(.bold)).foregroundStyle(Ink.main).frame(width: 40, height: 40).background(Ink.track, in: .circle) }.buttonStyle(.plain).accessibilityLabel(l) }
}
/// Two typical values side by side.
struct TwoBars: View {
    let p: Pattern, words: Words, habit: Habit?
    var body: some View {
        let s = words.sides(habit), top = max(p.withMiddle, p.withoutMiddle, 0.001)
        VStack(spacing: 9) { ForEach([(s.with, p.withMiddle, true), (s.without, p.withoutMiddle, false)], id: \.0) { n, v, y in
            VStack(alignment: .leading, spacing: 4) {
                HStack { Text(n).foregroundStyle(Ink.sub); Spacer(); Text(words.outcomeValue(p.outcome, v)).fontWeight(.semibold).foregroundStyle(Ink.main) }.font(.subheadline)
                GeometryReader { g in Capsule().fill(y ? AnyShapeStyle(LinearGradient(colors: [Tone.training.soft, Color(0x17A561, 0x35C776)], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(LinearGradient(colors: [Color(0x3D7BF2, 0x5B93FA), Color(0x8FB8FF, 0xA9C8FF)], startPoint: .leading, endPoint: .trailing))).frame(width: max(12, g.size.width * CGFloat(v / top))) }.frame(height: 14)
            }.accessibilityElement(children: .combine)
        } }
    }
}

// MARK: Check in

struct CheckInView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    let day: Day
    @State private var c = CheckIn()
    @State private var ready = false
    @State private var more = false
    var body: some View {
        let t = m.today
        SheetFrame(title: day == t ? "Today" : m.words.when(day, today: t)) {
            VStack(alignment: .leading, spacing: 12) {
                Text(day == t ? "How do you feel?" : "How did you feel?").font(.title2.weight(.bold))
                HStack(spacing: 10) { ForEach(Feeling.allCases, id: \.self) { f in let on = c.feeling == f
                    Button { c.feeling = on ? nil : f } label: { VStack(spacing: 8) { Image(systemName: FeelMonth.symbol(f)).font(.system(size: 30, weight: .semibold)); Text(FeelMonth.word(f)).font(.headline) }.foregroundStyle(on ? (f == .rough ? .white : Color(hex: 0x1C2733)) : Ink.main).frame(maxWidth: .infinity, minHeight: 98).background(on ? AnyShapeStyle(FeelMonth.color(f).gradient) : AnyShapeStyle(Ink.card), in: .rect(cornerRadius: 24, style: .continuous)) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("feel-\(FeelMonth.word(f))")
                } }
            }
            VStack(alignment: .leading, spacing: 20) {
                FiveSteps(title: "Energy", low: "Very low", high: "Very high", tone: .energy, value: $c.energy)
                FiveSteps(title: "Stress", low: "None", high: "A lot", tone: .heart, value: $c.stress)
                FiveSteps(title: "Mood", low: "Low", high: "Great", value: $c.mood)
                if more { FiveSteps(title: "Sore muscles", low: "Not at all", high: "Very", tone: .training, value: $c.soreness); FiveSteps(title: "Focus", low: "Scattered", high: "Sharp", value: $c.focus) }
            }.padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
            let on = m.records.habits.filter(\.on), own = m.records.goals.compactMap { g -> String? in if case .custom(let s) = g.kind, !g.paused { return s }; return nil }
            if !on.isEmpty || !own.isEmpty { Group_(title: day == t ? "What did you do today?" : "What did you do?", note: "Leave one empty if you don’t remember. Empty never counts as no.") {
                ForEach(on) { h in habit(h.id, h.name, h.symbol, auto: c.habits[h.id] == nil ? m.a.finder.did(h, day).map(\.yes) : nil) }
                ForEach(own, id: \.self) { s in habit("goal:" + s, s, "target", auto: nil) }
            } }
            if more {
                Text("Anything bothering you?").font(.headline)
                FlowLayout { ForEach(symptomChoices.filter { !["Tender breasts", "Bloated", "Cramps"].contains($0) || m.records.follows(.cycle) || m.records.follows(.pregnancy) || m.records.follows(.menopause) }, id: \.self) { s in Button { if c.symptoms.contains(s) { c.symptoms.remove(s) } else { c.symptoms.insert(s) } } label: { Pill(text: s, on: c.symptoms.contains(s)) }.buttonStyle(.plain).accessibilityAddTraits(c.symptoms.contains(s) ? .isSelected : []) } }
            } else { Button("Add more, like soreness or a headache") { withAnimation { more = true } }.font(.headline).foregroundStyle(Ink.act).frame(minHeight: 44) }
            VStack(alignment: .leading, spacing: 8) { Text("A note, if you like").font(.headline); TextField("What was on your mind?", text: $c.note, axis: .vertical).lineLimit(3...8).padding(16).background(Ink.card, in: .rect(cornerRadius: 20, style: .continuous)).accessibilityIdentifier("note") }
            Button("Save") { save() }.buttonStyle(MainButton()).accessibilityIdentifier("saveCheckIn")
        }.onAppear { if !ready { c = m.checkIn(day); more = c.soreness != nil || c.focus != nil || !c.symptoms.isEmpty; ready = true } }
    }
    private func habit(_ id: String, _ name: String, _ symbol: String, auto: Bool?) -> some View {
        Row(icon: symbol, tint: Tone.pattern.text, title: name, detail: auto.map { $0 ? "Your watch says yes" : "Your watch says no" }) {
            HStack(spacing: 6) { ForEach([(Answer.no, "No"), (.yes, "Yes")], id: \.1) { v, l in
                let on = c.habits[id] == v
                Button { c.habits[id] = on ? nil : v } label: { Text(l).font(.subheadline.weight(.semibold)).foregroundStyle(on ? .white : Ink.main).frame(width: 50, height: 42).background(on ? AnyShapeStyle(v == .yes ? Tone.pattern.bottom : Ink.axis) : AnyShapeStyle(Ink.track), in: .rect(cornerRadius: 14, style: .continuous)).overlay { if !on, auto == (v == .yes) { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Tone.pattern.mark, lineWidth: 1.5) } } }.buttonStyle(.plain).accessibilityLabel("\(name), \(l)").accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("\(id)-\(l)")
            } }
        }
    }
    private func save() {
        c.note = c.note.trimmingCharacters(in: .whitespacesAndNewlines); c.at = m.now
        m.change { r in if c.isEmpty { r.checkIns[day] = nil } else { r.checkIns[day] = c } }
        m.say(c.isEmpty ? "Nothing saved" : "Saved"); dismiss()
    }
}

// MARK: One day

struct DayView: View {
    @Environment(AppModel.self) private var m
    @State private var day: Day
    init(day: Day) { _day = State(initialValue: day) }
    private struct E: Identifiable { var at: Double, end: Double?, icon: String, tone: Tone, title: String, detail: String, to: Route?; var id: String { title + "\(at)" } }
    var body: some View {
        let a = m.a, w = a.words, c = m.checkIn(day), e = events(a, w)
        PlainPage(title: w.when(day, today: a.today), wash: .look) {
            DayStepper(day: $day, ink: Ink.main) { "\(w.weekday($0)), \(w.dateYear($0))" }
            if !c.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        if let f = c.feeling { Image(systemName: FeelMonth.symbol(f)).font(.title2.weight(.semibold)).foregroundStyle(f == .rough ? .white : Color(hex: 0x1C2733)).frame(width: 54, height: 54).background(FeelMonth.color(f).gradient, in: .rect(cornerRadius: 17, style: .continuous)) }
                        VStack(alignment: .leading) { Text("You said").font(.subheadline.weight(.semibold)).foregroundStyle(Tone.pattern.text); Text(c.feeling.map { ["", "A rough day", "An okay day", "A good day"][$0.rawValue] } ?? "Your check-in").font(.title3.weight(.semibold)) }
                    }
                    if !c.note.isEmpty { Text(c.note).font(.body).foregroundStyle(Ink.main) }
                    HStack(spacing: 18) { ForEach([("Energy", c.energy, Tone.energy), ("Stress", c.stress, .heart), ("Mood", c.mood, .pattern)], id: \.0) { n, v, t in if let v { VStack(alignment: .leading, spacing: 5) { Text(n).font(.footnote.weight(.medium)).foregroundStyle(Ink.sub); HStack(spacing: 3) { ForEach(1...5, id: \.self) { Capsule().fill($0 <= v ? AnyShapeStyle(t.mark) : AnyShapeStyle(Ink.track)).frame(height: 9) } } }.frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel("\(n), \(v) of 5") } } }
                    let yes = m.records.habits.filter { c.habits[$0.id] == .yes }.map(\.name) + c.symptoms.sorted()
                    if !yes.isEmpty { FlowLayout(spacing: 6, line: 6) { ForEach(yes, id: \.self) { Text($0).font(.footnote.weight(.semibold)).foregroundStyle(Ink.main).padding(.horizontal, 12).frame(minHeight: 32).background(Ink.track, in: .capsule) } } }
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
            }
            Button(c.isEmpty ? "Add how it was" : "Change what you said") { m.sheet = .checkIn(day) }.buttonStyle(QuietButton())
            if e.isEmpty { NotYet(title: "Nothing recorded", text: "There is no data from this day.", icon: "calendar") }
            else {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) { Text("Your day, hour by hour").font(.subheadline.weight(.semibold)).foregroundStyle(Tone.look.text); Text(headline(a, w)).font(.title3.weight(.semibold)) }
                    DayStrip(blocks: e.compactMap { x in x.end.map { (x.at, $0, x.tone) } }, now: day == a.today ? Double(a.calendar.minuteOfDay(a.now)) : nil, words: w)
                    VStack(spacing: 0) { ForEach(Array(e.enumerated()), id: \.element.id) { i, x in
                        let row = HStack(alignment: .top, spacing: 12) {
                            VStack(spacing: 0) { Image(systemName: x.icon).font(.footnote.weight(.bold)).foregroundStyle(x.tone.darkInk ? Color(hex: 0x231500) : .white).frame(width: 32, height: 32).background(x.tone.darkInk ? AnyShapeStyle(x.tone.mark) : AnyShapeStyle(x.tone.bottom), in: .circle); if i < e.count - 1 { Rectangle().fill(Ink.grid).frame(width: 2).frame(minHeight: 20) } }
                            VStack(alignment: .leading, spacing: 1) { Text(x.title).font(.body.weight(.semibold)).foregroundStyle(Ink.main); Text(x.detail).font(.subheadline).foregroundStyle(Ink.sub) }.padding(.top, 5).padding(.bottom, 14)
                            Spacer(minLength: 4); if x.to != nil { Chevron().padding(.top, 9) }
                        }.contentShape(.rect)
                        if let r = x.to { NavigationLink(value: r) { row }.buttonStyle(.plain) } else { row }
                    } }
                }.padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
            }
        }
    }
    private func headline(_ a: Analysis, _ w: Words) -> String {
        let s = a.sleep[day].map { "\(w.hm($0.asleep)) of sleep" }, x = a.activeMinutes(day), k = x > 0 ? "\(w.hm(x)) active" : nil
        return [s, k].compactMap { $0 }.joined(separator: ", ").nonEmpty ?? "A quiet day"
    }
    private func events(_ a: Analysis, _ w: Words) -> [E] {
        var o: [E] = [], cal = a.calendar; cal.timeZone = a.calendar.timeZone
        let zero = day.date(cal), at = { (d: Date) in d.timeIntervalSince(zero) / 60 }
        if let n = a.sleep[day] {
            o.append(.init(at: max(0, at(n.main.start)), end: at(n.main.end), icon: "moon.fill", tone: .sleep, title: "Slept \(w.hm(n.asleep))", detail: "\(w.time(n.main.start)) to \(w.time(n.main.end))", to: .sleep(day)))
            for s in n.naps { o.append(.init(at: at(s.start), end: at(s.end), icon: "bed.double.fill", tone: .sleep, title: "Nap, \(w.hm(s.asleep))", detail: w.time(s.start), to: nil)) }
        }
        for x in a.workouts(on: day) { o.append(.init(at: at(x.start), end: at(x.end), icon: x.activity.symbol, tone: .training, title: "\(x.name ?? w.activity(x.activity)), \(w.hm(x.minutes))", detail: w.time(x.start) + (x.km.map { ", \(w.distance($0))" } ?? ""), to: .workout(x.id))) }
        if let s = a.data[.steps, day], s > 0 { o.append(.init(at: 1438, end: nil, icon: "figure.walk", tone: .movement, title: "\(w.number(s)) steps", detail: "All day", to: .movement)) }
        if let s = a.stressHistory[day] { o.append(.init(at: 1439, end: nil, icon: "waveform", tone: .energy, title: "Mostly \(w.level(s).lowercased())", detail: "Stress while you sat still", to: .stressDay(day))) }
        if let n = a.sleep[day + 1], at(n.main.start) < 1440 { o.append(.init(at: at(n.main.start), end: 1440, icon: "moon.stars.fill", tone: .sleep, title: "Fell asleep", detail: w.time(n.main.start), to: .sleep(day + 1))) }
        return o.sorted { $0.at < $1.at }
    }
}
extension String { var nonEmpty: String? { isEmpty ? nil : self } }
struct DayStrip: View {
    let blocks: [(Double, Double, Tone)], now: Double?, words: Words
    var body: some View {
        VStack(spacing: 5) {
            GeometryReader { g in let x = { (v: Double) in g.size.width * CGFloat(min(1440, max(0, v)) / 1440) }
                ZStack(alignment: .leading) { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Ink.track); ForEach(Array(blocks.enumerated()), id: \.offset) { _, b in RoundedRectangle(cornerRadius: 8, style: .continuous).fill(b.2.mark.gradient).frame(width: max(6, x(b.1) - x(b.0))).offset(x: x(b.0)) }; if let n = now { Capsule().fill(Ink.main).frame(width: 3, height: 44).offset(x: x(n)) } }.clipShape(.rect(cornerRadius: 11, style: .continuous))
            }.frame(height: 38)
            HStack { ForEach([0, 360, 720, 1080], id: \.self) { Text(words.hour(Double($0))).frame(maxWidth: .infinity, alignment: .leading) } }.font(.caption.weight(.medium)).foregroundStyle(Ink.axis).lineLimit(1).minimumScaleFactor(0.7)
        }.accessibilityHidden(true)
    }
}

// MARK: Habits

struct HabitsView: View {
    @Environment(AppModel.self) private var m
    @State private var name = ""
    @State private var adding = false
    var body: some View {
        PlainPage(title: "Edit check-in", wash: .pattern) {
            Text("Choose what your check-in asks. Fewer is easier to keep up.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            Group_ { ForEach(m.records.habits) { h in
                HStack { Toggle(isOn: Binding { h.on } set: { v in m.change { r in if let i = r.habits.firstIndex(where: { $0.id == h.id }) { r.habits[i].on = v } } }) { Row(icon: h.symbol, tint: Tone.pattern.text, title: h.name, detail: h.from == nil ? nil : "Filled in from your watch") { EmptyView() } }.tint(Tone.pattern.mark)
                    if h.custom { Button { m.change { $0.habits.removeAll { $0.id == h.id } } } label: { Image(systemName: "trash").foregroundStyle(Ink.axis).frame(width: 40, height: 44) }.accessibilityLabel("Delete \(h.name)") } }
            } }
            Group_(title: "Add your own", note: "Something with a clear yes or no, like “Took a cold shower”.") { HStack { TextField("Name", text: $name).frame(minHeight: 48).accessibilityIdentifier("habitName").onSubmit(add); Button("Add", action: add).font(.headline).foregroundStyle(Ink.act).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("addHabit") } }
        }
    }
    private func add() { let n = name.trimmingCharacters(in: .whitespaces); guard !n.isEmpty else { return }; m.change { $0.habits.append(.init(id: UUID().uuidString, name: n, symbol: "star.fill", custom: true)) }; name = ""; m.say("\(n) added") }
}

// MARK: Patterns

struct PatternsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, clear = m.clearPatterns, early = m.patterns.filter { $0.sure == .tooEarly }, n = m.records.checkIns.count, nothing = Dictionary(grouping: early.filter { min($0.withDays.count, $0.withoutDays.count) >= 15 }, by: \.habit)
        PlainPage(title: "Patterns", wash: .pattern) {
            Text(clear.isEmpty ? "Nothing clear yet" : "\(w.count(clear.count, "pattern")) in your last 90 days").font(.title.weight(.bold)).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
            Text("Things that went together. That doesn’t mean one caused the other.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            if clear.isEmpty { NotYet(title: n < 20 ? "This needs a few more weeks" : "No clear link so far", text: n < 20 ? "Patterns need at least 10 days with a habit and 10 without. You have \(w.count(n, "check-in"))." : "What you note down doesn’t show a clear effect on your sleep or how you feel. That is an answer too.", icon: "sparkle.magnifyingglass", action: ("Check in", { m.sheet = .checkIn(m.isEvening ? m.today : m.today - 1) })) }
            ForEach(clear) { p in Card(tone: tone(p.outcome), icon: a.habit(p.habit)?.symbol, label: w.outcomeName(p.outcome), trailing: p.sure.words, title: w.patternTitle(p, a.habit(p.habit)), to: .pattern(p.id)) { TwoBars(p: p, words: w, habit: a.habit(p.habit)) } }
            if !nothing.isEmpty { Group_(title: "Looked at, no clear link", note: "Enough days to notice a big effect. None showed up.") { ForEach(nothing.keys.filter { k in !clear.contains { $0.habit == k } }.sorted(), id: \.self) { k in if let h = a.habit(k) { Row(icon: h.symbol, tint: Ink.axis, title: h.name) { Text("\(nothing[k]!.map { $0.withDays.count + $0.withoutDays.count }.max()!) days").font(.footnote).foregroundStyle(Ink.sub) } } } } }
            Button { m.sheet = .newTrial(nil, nil) } label: { Label("Try something for 2 weeks", systemImage: "flask.fill") }.buttonStyle(QuietButton())
        }
    }
    private func tone(_ o: Outcome) -> Tone { switch o { case .fallAsleep, .sleepLength, .awake, .deep: .sleep; case .sleepingHeart, .variation: .heart; case .recovery: .recovery; case .energyFelt, .stressSeen: .energy; case .moodFelt: .pattern } }
}

struct PatternView: View {
    @Environment(AppModel.self) private var m
    let id: String
    @State private var showDays = false
    var body: some View {
        let a = m.a, w = a.words
        if let p = m.pattern(id) {
            let h = a.habit(p.habit), s = w.sides(h), night = ![.energyFelt, .moodFelt, .stressSeen].contains(p.outcome)
            SubjectPage(tone: .pattern, title: "Pattern") {
                HeroTitle(w.patternTitle(p, h)); HeroText("Each dot is one \(night ? "night" : "day") from the last 90. The white bars show a typical one.")
                TwoSides(pattern: p, sides: s, words: w).padding(.top, 20)
            } cards: {
                let b = bins(p, w)
                Card(tone: .pattern, icon: "rectangle.split.1x2.fill", label: w.outcomeName(p.outcome), title: b.title, note: b.note) { MirrorBars(bins: b.bins, withCount: p.withDays.count, withoutCount: p.withoutDays.count, sides: s) }
                Card(tone: .pattern, icon: "checkmark.shield.fill", label: "How sure is this?", title: "It’s a pattern, not proof", note: [p.alsoCommon.map { w.alsoSentence(a.habit($0)) }, p.holdsAllWeek.map { $0 ? "It looks the same on weekdays and weekends." : "It doesn’t look the same on weekdays and weekends." }].compactMap { $0 }.joined(separator: " ").nonEmpty) { SureBar(sure: p.sure, tone: .training) }
                if let x = m.runningTrial(), x.habit == p.habit { Card(tone: .pattern, icon: "flask.fill", label: "You’re trying this", title: "Day \(m.today - x.start + 1) of \(x.plan.count)", to: .trial(x.id)) { PlanDots(plan: x.plan, done: Dictionary(uniqueKeysWithValues: x.did.map { ($0.key - x.start, $0.value) }), today: m.today - x.start) } }
                else { Card(tone: .pattern, icon: "flask.fill", label: "Find out for yourself", title: "Try it for 2 weeks", note: "Do it on 7 of the next 14 days. Then compare: \(w.outcomeName(p.outcome).lowercasedFirst).", touchable: true) { PlanDots(plan: TrialMaker.plan(days: 14, seed: 4)); Button("Try it") { m.sheet = .newTrial(p.habit, p.outcome) }.buttonStyle(MainButton()).accessibilityIdentifier("startTest") } }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { let on = m.records.savedPatterns.contains(id); Button { m.change { if on { $0.savedPatterns.remove(id) } else { $0.savedPatterns.insert(id) } }; m.say(on ? "Removed from your saved patterns" : "Pattern saved") } label: { Image(systemName: on ? "bookmark.fill" : "bookmark").foregroundStyle(.white) }.accessibilityLabel(on ? "Remove from saved" : "Save this pattern") } }
        } else { PlainPage(title: "Pattern", wash: .pattern) { NotYet(title: "This pattern is gone", text: "With newer days it no longer stands out. Patterns can fade.", icon: "sparkle.magnifyingglass") } }
    }
    private func bins(_ p: Pattern, _ w: Words) -> (bins: [MirrorBars.B], title: String, note: String) {
        let v = p.days.map(\.value), o = p.outcome
        var cut: [Double]
        if o == .fallAsleep { cut = [10, 20, 30] } else if [.energyFelt, .moodFelt].contains(o) { cut = [2.5, 3.5, 4.5] } else if o == .stressSeen { cut = [2.5, 3.5, 4.5] } else {
            let r = o == .sleepLength ? 30.0 : 1, q = [0.25, 0.5, 0.75].map { (Stats.quantile(v, $0) / r).rounded() * r }; cut = Array(Set(q)).sorted()
        }
        let whole = o == .fallAsleep || o == .awake || o == .deep || o == .sleepingHeart || o == .variation || o == .recovery
        let f = { (x: Double) in o == .sleepLength ? w.hm(x) : w.number(x) }
        func name(_ i: Int) -> String {
            if o == .energyFelt || o == .moodFelt { return ["1 or 2", "3", "4", "5"][i] }; if o == .stressSeen { return ["Very calm", "Calm", "Medium", "Tense"][i] }
            if i == 0 { return "Under \(f(cut[0]))" + (o == .fallAsleep ? " min" : "") }; if i == cut.count { return "\(f(cut[i - 1])) or more" }
            return "\(f(cut[i - 1])) to \(f(cut[i] - (whole ? 1 : 0)))"
        }
        let idx = { (x: Double) in cut.firstIndex { x < $0 } ?? cut.count }
        var b = (0...cut.count).map { MirrorBars.B(name: name($0), with: 0, without: 0) }
        for d in p.days { if d.yes { b[idx(d.value)].with += 1 } else { b[idx(d.value)].without += 1 } }
        if !o.lessIsBetter { b.reverse() }
        let half = max(1, b.count / 2), a1 = b.prefix(half).reduce(0) { $0 + $1.with }, b1 = b.prefix(half).reduce(0) { $0 + $1.without }, edge = o.lessIsBetter ? cut[half - 1] : cut[cut.count - half], unit = o.isMinutes || o == .deep ? " minutes" : ""
        let side = o == .energyFelt || o == .moodFelt ? "4 or 5" : o == .stressSeen ? "Calm" : o.lessIsBetter ? "Under \(f(edge))\(unit)" : "\(f(edge))\(unit) or more", s = w.sides(m.a.habit(p.habit))
        return (b, "\(side), \(a1) of \(p.withDays.count) times \(w.onDays(m.a.habit(p.habit)))", "\(s.without): \(b1) of \(p.withoutDays.count) times.")
    }
}

// MARK: Trying something for two weeks

struct TrialsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let w = m.words, all = m.records.trials.sorted { $0.start > $1.start }
        PlainPage(title: "Try it for 2 weeks", wash: .pattern) {
            Text("Find out what helps you").font(.title.weight(.bold)).padding(.horizontal, 4)
            Text("PulseCore picks at random on which days you do it and on which you don’t. Then it compares them, which is fairer than a guess.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            if m.runningTrial() == nil { Button("Try something") { m.sheet = .newTrial(nil, nil) }.buttonStyle(MainButton()).accessibilityIdentifier("newTest") }
            ForEach(all) { x in
                let over = x.ended || m.today > x.last + 1
                Card(tone: .pattern, icon: "flask.fill", label: over ? "Finished \(w.when(x.last, today: m.today).lowercased() == "yesterday" ? "yesterday" : w.date(min(x.last, m.today)))" : "Day \(m.today - x.start + 1) of \(x.plan.count)", title: over ? TrialView.title(x, TrialMaker.result(x, m.a.finder), w) : "\(x.habitName) and \(w.outcomeName(x.outcome).lowercasedFirst)", to: .trial(x.id)) { PlanDots(plan: x.plan, done: Dictionary(uniqueKeysWithValues: x.did.map { ($0.key - x.start, $0.value) }), today: over ? nil : m.today - x.start) }
            }
            if m.runningTrial() != nil { Text("One at a time, so they don’t mix.").font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6) }
        }
    }
}
struct NewTrialView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var habit: String?
    @State private var outcome: Outcome?
    @State private var seed = UInt64.random(in: 1...9_999_999)
    @State private var length = 14
    init(habit: String?, outcome: Outcome?) { _habit = State(initialValue: habit); _outcome = State(initialValue: outcome) }
    // Tests of alcohol or skipped medicines aren't offered: nobody should drink because an app told them to.
    private var choices: [Habit] { m.records.habits.filter { !["alcohol", "travel", "nap"].contains($0.id) } }
    var body: some View {
        let w = m.words, h = choices.first { $0.id == habit }, plan = TrialMaker.plan(days: length, seed: seed), busy = m.runningTrial()
        SheetFrame(title: "Try something") {
            if let b = busy { NotYet(title: "“\(b.habitName)” is still running", text: "Finish or stop it first. Two at once would mix.", icon: "flask.fill", action: ("Open it", { m.open(.trial(b.id), in: .journal) })) }
            else {
                Text("1. What do you want to try?").font(.headline)
                FlowLayout { ForEach(choices) { x in Button { habit = x.id } label: { Pill(text: x.name, icon: x.symbol, on: habit == x.id) }.buttonStyle(.plain).accessibilityAddTraits(habit == x.id ? .isSelected : []) } }
                Text("2. What should it change?").font(.headline)
                FlowLayout { ForEach(Outcome.allCases) { o in Button { outcome = o } label: { Pill(text: w.outcomeName(o), on: outcome == o) }.buttonStyle(.plain).accessibilityAddTraits(outcome == o ? .isSelected : []) } }
                Text("3. For how long?").font(.headline)
                Segments(options: [(14, "14 days"), (20, "20 days"), (28, "28 days")], pick: $length)
                if let h { Card(tone: .pattern, icon: "calendar", label: "Your plan", title: "\(h.name) on \(length / 2) days, not on the other \(length - length / 2)", note: "Each morning, Today says which kind of day it is. Starts \(m.isEvening ? "tomorrow" : "today"). A missed day is no problem.") { PlanDots(plan: plan) } }
                Button("Start") { start() }.buttonStyle(MainButton()).disabled(h == nil || outcome == nil).accessibilityIdentifier("confirmTest")
            }
        }
    }
    private func start() {
        guard let h = choices.first(where: { $0.id == habit }), let o = outcome else { return }
        let x = Trial(habit: h.id, habitName: h.name, outcome: o, start: m.isEvening ? m.today + 1 : m.today, plan: TrialMaker.plan(days: length, seed: seed))
        m.change { r in r.trials.append(x); if let i = r.habits.firstIndex(where: { $0.id == h.id }) { r.habits[i].on = true } }
        m.say("Started"); m.open(.trial(x.id), in: .journal)
    }
}
struct TrialView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var stopping = false
    static func title(_ x: Trial, _ r: TrialResult, _ w: Words) -> String {
        let found = switch r.verdict { case .changed: w.change(x.outcome, r.difference).lowercasedFirst; case .noDifference: "no real difference"; case .cantTell: "too close to tell" }
        return x.habitName + ": " + found
    }
    var body: some View {
        let a = m.a, w = a.words, t = a.today
        if let x = m.records.trials.first(where: { $0.id == id }) {
            let r = TrialMaker.result(x, a.finder), over = x.ended || t > x.last + 1, day = t - x.start, today = x.planned(t)
            SubjectPage(tone: .pattern, title: over ? "What you found" : "Trying it") {
                if over {
                    HeroTitle(Self.title(x, r, w))
                    HeroText(r.verdict == .changed ? "About \(size(x.outcome, gap(r, x.outcome), w)) \(r.difference > 0 ? "more" : "less") on those days." : r.verdict == .noDifference ? "Days with it and days without it came out about the same." : "There were too few days, or they jumped around too much. A longer try could settle it.")
                    if r.with.count + r.without.count > 3 { TrialDots(r: r, outcome: x.outcome, words: w).padding(.top, 20) }
                    HeroNote("\(r.kept) of \(r.planned) days went to plan. Only those are compared.")
                } else if day < 0 { HeroTitle("Starts tomorrow"); HeroText("\(x.habitName) and \(w.outcomeName(x.outcome).lowercasedFirst).") }
                else {
                    HeroTitle(today == nil ? "The last night is being counted" : today! ? "Today: \(x.habitName.lowercasedFirst)" : "Not today: \(x.habitName.lowercasedFirst)")
                    HeroText("Day \(min(day + 1, x.plan.count)) of \(x.plan.count). We’re watching \(w.outcomeName(x.outcome).lowercasedFirst).")
                    if today != nil { HStack(spacing: 10) { ForEach([(true, "I did"), (false, "I didn’t")], id: \.0) { v, l in let on = x.did[t] == v; Button { m.change { r in if let i = r.trials.firstIndex(where: { $0.id == id }) { r.trials[i].did[t] = on ? nil : v } } } label: { Label(l, systemImage: on ? "checkmark.circle.fill" : "circle").font(.headline).foregroundStyle(on ? .black : .white).frame(maxWidth: .infinity, minHeight: 52).background(on ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.18)), in: .capsule) }.buttonStyle(.plain).accessibilityIdentifier(v ? "did" : "didnt") } }.padding(.top, 18) }
                    HeroNote("The result stays hidden until the end, so it can’t sway you.")
                }
            } cards: {
                Card(tone: .pattern, icon: "calendar", label: "The plan", title: "\(x.plan.filter { $0 }.count) days with it, \(x.plan.filter { !$0 }.count) without") {
                    PlanDots(plan: x.plan, done: Dictionary(uniqueKeysWithValues: x.did.map { ($0.key - x.start, $0.value) }), today: over ? nil : day)
                    HStack(spacing: 14) { HStack(spacing: 5) { Circle().fill(Tone.training.mark).frame(width: 12, height: 12); Text("Do it") }; HStack(spacing: 5) { Circle().strokeBorder(Ink.axis, style: .init(lineWidth: 1.6, dash: [2.5, 2.5])).frame(width: 12, height: 12); Text("Don’t") }; HStack(spacing: 5) { Image(systemName: "checkmark").font(.caption2.weight(.heavy)); Text("Went to plan") } }.font(.footnote.weight(.medium)).foregroundStyle(Ink.sub)
                }
                if !over { let miss = days(x.start, min(t - 1, x.last)).filter { x.did[$0] == nil }; if !miss.isEmpty { Group_(title: "Days you haven’t answered", note: "Leave them if you don’t remember.") { ForEach(miss, id: \.self) { d in Row(title: w.when(d, today: t), detail: x.planned(d) == true ? "A day with it" : "A day without it") { HStack(spacing: 6) { ForEach([(false, "Didn’t"), (true, "Did")], id: \.0) { v, l in Button(l) { m.change { r in if let i = r.trials.firstIndex(where: { $0.id == id }) { r.trials[i].did[d] = v } } }.font(.subheadline.weight(.semibold)).foregroundStyle(Ink.main).padding(.horizontal, 12).frame(minHeight: 40).background(Ink.track, in: .capsule) } } } } } } }
                if over {
                    Card(tone: .pattern, icon: "checkmark.shield.fill", label: "How sure is this?", title: r.verdict == .changed ? "Better than a guess, still only about you" : r.verdict == .noDifference ? "A big effect is unlikely" : "The honest answer is: we don’t know", note: r.verdict == .cantTell ? "Trying it for longer, or on days that are more alike, can help." : r.verdict == .noDifference ? "A small one could still hide in so few days." : r.chance < 0.02 ? "A gap this big is very unlikely to be luck." : "A gap this big is unlikely to be luck.") { EmptyView() }
                    if m.runningTrial() == nil { Button("Try something else") { m.sheet = .newTrial(r.verdict == .cantTell ? x.habit : nil, r.verdict == .cantTell ? x.outcome : nil) }.buttonStyle(QuietButton()) }
                    Button("Delete this result", role: .destructive) { stopping = true }.buttonStyle(QuietButton())
                } else { Button("Stop trying this") { stopping = true }.buttonStyle(QuietButton()) }
            }
            .confirmationDialog(over ? "Delete this result?" : "Stop trying this?", isPresented: $stopping, titleVisibility: .visible) {
                if !over { Button("Stop and see the result so far") { m.change { r in if let i = r.trials.firstIndex(where: { $0.id == id }) { r.trials[i].ended = true } } } }
                Button("Delete it", role: .destructive) { if !m.paths[m.tab, default: []].isEmpty { m.paths[m.tab]!.removeLast() }; m.change { $0.trials.removeAll { $0.id == id } } }
            }
        } else { PlainPage(title: "Try it for 2 weeks") { NotYet(title: "This one is gone", text: "It was deleted.", icon: "flask.fill") } }
    }
    /// The gap between the two numbers as they are written on the chart, so the sum always adds up.
    private func gap(_ r: TrialResult, _ o: Outcome) -> Double { let a = Stats.mean(r.with), b = Stats.mean(r.without), k = [.sleepingHeart, .energyFelt, .moodFelt, .stressSeen].contains(o) ? 10.0 : 1; return ((a * k).rounded() - (b * k).rounded()) / k }
    private func size(_ o: Outcome, _ d: Double, _ w: Words) -> String { let v = abs(d); return switch o { case .fallAsleep, .awake, .deep: w.count(Int(v.rounded()), "minute"); case .sleepLength: w.longHM(v); case .sleepingHeart: "\(w.number(v, 1)) beats a minute"; case .variation: "\(w.number(v)) points"; case .recovery: w.count(Int(v.rounded()), "point"); case .energyFelt, .moodFelt: "\(w.number(v, 1)) of 5"; case .stressSeen: "\(w.number(v, 1)) of 10" } }
}
struct TrialDots: View {
    let r: TrialResult, outcome: Outcome, words: Words
    var body: some View {
        let all = r.with + r.without, pad = max(0.3, ((all.max() ?? 1) - (all.min() ?? 0)) * 0.15), lo = max(0, (all.min() ?? 0) - pad), hi = (all.max() ?? 1) + pad
        VStack(alignment: .leading, spacing: 16) {
            Text(words.outcomeUnit(outcome)).font(.footnote.weight(.medium)).opacity(0.88)
            ForEach([("With it", r.with, Color(hex: 0x9CF5B4)), ("Without it", r.without, Color(hex: 0x9CC9FF))], id: \.0) { n, v, c in
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text(n).font(.subheadline.weight(.semibold)); Spacer(); Text("Typically \(words.outcomeValue(outcome, Stats.mean(v)))").font(.subheadline.weight(.bold)) }
                    GeometryReader { g in let x = { (k: Double) in (g.size.width - 16) * CGFloat((k - lo) / (hi - lo)) }
                        ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.14)).frame(height: 30); ForEach(Array(v.enumerated()), id: \.offset) { i, k in Circle().fill(c.opacity(0.75)).frame(width: 14, height: 14).offset(x: x(k), y: CGFloat(i % 3 - 1) * 5) }; Capsule().fill(.white).frame(width: 4, height: 40).offset(x: x(Stats.mean(v)) + 5) }.frame(maxHeight: .infinity)
                    }.frame(height: 42)
                }.accessibilityElement(children: .combine)
            }
            HStack { Text(words.outcomeValue(outcome, lo)); Spacer(); Text(words.outcomeValue(outcome, hi)) }.font(.caption.weight(.medium)).opacity(0.86)
        }
    }
}
