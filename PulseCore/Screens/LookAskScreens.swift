import SwiftUI
import Charts
import PulseEngine
import FoundationModels

// MARK: Look back

struct LookBackView: View {
    @Environment(AppModel.self) private var m
    @State private var span = Span.month
    var body: some View {
        let a = m.a, w = a.words, c = a.lookBack(span), r = span.range(a.today)
        SubjectPage(tone: .look, title: "Look back") {
            Segments(options: [(Span.week, "Week"), (.month, "Month"), (.year, "Year")], pick: $span, onField: true).padding(.bottom, 16)
            Text(span == .year ? "\(w.dateYear(Day(r.now.lowerBound))) to \(w.dateYear(Day(r.now.upperBound)))" : "\(w.date(Day(r.now.lowerBound))) to \(w.date(Day(r.now.upperBound)))").font(.subheadline.weight(.semibold)).opacity(0.88)
            HeroTitle(c.isEmpty ? "Not enough days yet" : a.lookBackTitle(c, span))
            if c.isEmpty { HeroText("A week needs at least three days with data.") }
            else if span == .year, bloom.count >= 4 { YearBloom(values: bloom, ink: .white).padding(.top, 12); HeroNote("Hours you were active in each month. Longer means more.") }
            else { ShiftChart(changes: c.filter { $0.before != nil }, words: w).padding(.top, 18); HeroNote("Next to the \(span.rawValue) before. Only the bright ones are bigger than your normal ups and downs.") }
        } cards: {
            let new = c.filter(\.clear), same = c.filter { !$0.clear }
            ForEach(new) { x in Card(tone: tone(x.topic), icon: icon(x.topic), label: w.topicName(x.topic), title: w.changeTitle(x, span).trimmingCharacters(in: .init(charactersIn: ".")), note: w.changeNote(x, span)) { ChangeChart(change: x, tone: tone(x.topic), words: w) } }
            if !same.isEmpty {
                Fold(title: new.isEmpty ? "See each part" : "\(w.count(same.count, "thing")) stayed about the same", detail: same.map { w.topicName($0.topic) }.prefix(3).joined(separator: ", ") + (same.count > 3 ? " and more" : ""), icon: "equal.circle.fill", tone: .look) {
                    Group_ { ForEach(same) { x in Row(icon: icon(x.topic), tint: tone(x.topic).text, title: w.topicName(x.topic), detail: w.changeNote(x, span)) { Text(w.topicValue(x.topic, x.now)).font(.headline).foregroundStyle(Ink.main) } } }
                }
            }
            NavigationLink(value: Route.years) { Row(icon: "mountain.2.fill", tint: Tone.look.text, title: "Over the years", detail: "Sleep, heart and fitness in the long run") }.buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 8).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityIdentifier("years")
            if !c.isEmpty { SharePage(span: span) }
        }
    }
    private var bloom: [(month: Int, value: Double)] {
        let a = m.a, g = Dictionary(grouping: a.data.workouts.filter { a.today - Day($0.start, a.calendar) < 365 }) { Day($0.start, a.calendar).monthStart }.mapValues { $0.reduce(0) { $0 + $1.minutes } / 60 }
        return g.keys.sorted().suffix(12).map { ($0.month, g[$0]!) }
    }
    private func tone(_ t: Change.Topic) -> Tone { switch t { case .sleep, .bedtime: .sleep; case .restingHeart: .heart; case .recovery: .recovery; case .active, .strength, .fitness: .training; case .steps: .movement; case .weight: .weight; case .mood: .pattern } }
    private func icon(_ t: Change.Topic) -> String { switch t { case .sleep: "moon.stars.fill"; case .bedtime: "bed.double.fill"; case .restingHeart: "heart.fill"; case .recovery: "leaf.fill"; case .active: "figure.run"; case .strength: "dumbbell.fill"; case .steps: "figure.walk"; case .fitness: "lungs.fill"; case .weight: "scalemass.fill"; case .mood: "sun.max.fill" } }
}
/// Each kind of change has the drawing that shows it best: amounts as columns, a pulse as a line, a moved bedtime or a slow change as a step from then to now.
struct ChangeChart: View {
    let change: Change, tone: Tone, words: Words
    var body: some View {
        switch change.topic {
        case .sleep, .active, .steps: columns
        case .restingHeart, .recovery: if change.series.compactMap({ $0 }).count >= 3 { Spark(values: change.series, tone: tone).frame(height: 64) }
        case .strength: dots
        case .bedtime, .fitness, .weight, .mood: step
        }
    }
    private var columns: some View {
        let v = change.series, top = max(v.compactMap { $0 }.max() ?? 1, change.before ?? 0, 0.001), weekly = change.topic == .active && v.count <= 7
        return ZStack(alignment: .bottom) {
            HStack(alignment: .bottom, spacing: 6) { ForEach(Array(v.enumerated()), id: \.offset) { _, x in RoundedRectangle(cornerRadius: 7, style: .continuous).fill(x == nil ? AnyShapeStyle(Ink.track) : AnyShapeStyle(LinearGradient(colors: [tone.mark, tone.soft], startPoint: .top, endPoint: .bottom))).frame(maxWidth: 34).frame(height: x.map { max(6, 84 * CGFloat($0 / top)) } ?? 6) } }
            if let b = change.before, !weekly { Line().stroke(Ink.main, style: .init(lineWidth: 1.6, dash: [4, 4])).frame(height: 1.6).offset(y: -84 * CGFloat(b / top)) }
        }.frame(maxWidth: .infinity).frame(height: 88, alignment: .bottom).overlay(alignment: .topTrailing) { if change.before != nil, !weekly { HStack(spacing: 5) { Line().stroke(Ink.main, style: .init(lineWidth: 1.6, dash: [4, 4])).frame(width: 18, height: 1.6); Text("Before").font(.caption.weight(.semibold)).foregroundStyle(Ink.sub) }.offset(y: -14) } }.padding(.top, 14).accessibilityHidden(true)
    }
    nonisolated private struct Line: Shape { func path(in r: CGRect) -> Path { var p = Path(); p.move(to: .init(x: r.minX, y: r.midY)); p.addLine(to: .init(x: r.maxX, y: r.midY)); return p } }
    /// Days a week, as days of a week.
    private var dots: some View {
        VStack(alignment: .leading, spacing: 8) { ForEach([("Before", change.before ?? 0, false), ("Now", change.now, true)], id: \.0) { n, v, now in
            HStack(spacing: 8) { Text(n).font(.footnote.weight(now ? .bold : .medium)).foregroundStyle(now ? Ink.main : Ink.sub).frame(width: 52, alignment: .leading)
                ForEach(0..<7, id: \.self) { i in let part = min(1, max(0, v - Double(i))); GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Ink.track); Capsule().fill(now ? tone.mark : tone.soft).frame(width: g.size.width).mask(alignment: .leading) { Rectangle().frame(width: g.size.width * part) } } }.frame(height: 18) } } } }.drawnText().accessibilityHidden(true)
    }
    /// Then and now on one line, with an arrow between them.
    @ViewBuilder private var step: some View {
        if let b = change.before {
            let up = change.now > b
            HStack(spacing: 10) {
                spot("Before", b, false); ZStack { Capsule().fill(tone.soft.opacity(0.5)).frame(height: 4); Image(systemName: "chevron.right").font(.headline.weight(.heavy)).foregroundStyle(tone.mark) }.offset(y: up == (change.topic != .bedtime) ? -2 : 2); spot("Now", change.now, true)
            }.drawnText().accessibilityHidden(true)
        }
    }
    private func spot(_ t: String, _ v: Double, _ now: Bool) -> some View { VStack(spacing: 2) { Text(words.topicValue(change.topic, v)).font(.headline).foregroundStyle(now ? .white : Ink.main); Text(t).font(.caption.weight(.medium)).foregroundStyle(now ? .white.opacity(0.88) : Ink.sub) }.padding(.horizontal, 16).padding(.vertical, 10).background(now ? AnyShapeStyle(tone.field) : AnyShapeStyle(Ink.track), in: .rect(cornerRadius: 16, style: .continuous)) }
}
/// Less to the left, more to the right. The size is the change next to the person's own level.
struct ShiftChart: View {
    let changes: [Change], words: Words
    var body: some View {
        let v = changes.map { c in c.topic == .bedtime ? c.difference / 60 : c.difference / max(1e-6, abs(c.before ?? 1)) * (c.topic == .active || c.topic == .strength ? 0.5 : 2) }, top = max(0.2, v.map(abs).max() ?? 1)
        VStack(spacing: 9) {
            HStack { Text("Less").frame(maxWidth: .infinity, alignment: .leading); Text("More").frame(maxWidth: .infinity, alignment: .trailing) }.font(.caption.weight(.semibold)).opacity(0.8).padding(.leading, 128)
            ForEach(Array(changes.enumerated()), id: \.element.id) { i, c in
                HStack(spacing: 8) {
                    Text(c.topic == .bedtime ? (c.difference < 0 ? "Fell asleep earlier" : "Fell asleep later") : words.topicName(c.topic)).font(.footnote.weight(c.clear ? .bold : .medium)).opacity(c.clear ? 1 : 0.8).frame(width: 120, alignment: .leading).drawnText().lineLimit(2).minimumScaleFactor(0.8)
                    GeometryReader { g in let half = g.size.width / 2, x = half * CGFloat(max(-1, min(1, v[i] / top))) * 0.94
                        ZStack { Rectangle().fill(.white.opacity(0.35)).frame(width: 1.5)
                            Capsule().fill(c.clear ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x7DF0B0), .white], startPoint: v[i] > 0 ? .leading : .trailing, endPoint: v[i] > 0 ? .trailing : .leading)) : AnyShapeStyle(.white.opacity(0.35))).frame(width: max(5, abs(x)), height: 16).offset(x: x / 2) }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }.frame(height: 26)
                }.accessibilityElement(children: .ignore).accessibilityLabel("\(words.topicName(c.topic)): \(c.difference > 0 ? "more" : "less")\(c.clear ? "" : ", within normal ups and downs")")
            }
        }
    }
}
/// One page to print, or to take to a doctor.
struct SharePage: View {
    @Environment(AppModel.self) private var m
    let span: Span
    @State private var file: URL?
    var body: some View {
        Group {
            if let f = file { ShareLink(item: f) { Label("Share the page", systemImage: "square.and.arrow.up") }.buttonStyle(MainButton()) }
            else { Button { file = make() } label: { Label("Make a page to print or share", systemImage: "doc.text.fill") }.buttonStyle(QuietButton()) }
        }.onChange(of: span) { file = nil }
    }
    private func make() -> URL? {
        let r = ImageRenderer(content: PrintPage(a: m.a, span: span, example: m.isExample).frame(width: 612).environment(\.colorScheme, .light)), u = URL.temporaryDirectory.appending(path: "PulseCore \(span.rawValue).pdf")
        r.render { size, draw in
            var box = CGRect(origin: .zero, size: .init(width: 612, height: max(792, size.height)))
            guard let c = CGContext(u as CFURL, mediaBox: &box, nil) else { return }
            c.beginPDFPage(nil); c.translateBy(x: 0, y: box.height - size.height); draw(c); c.endPDFPage(); c.closePDF()
        }
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
}
struct PrintPage: View {
    let a: Analysis, span: Span, example: Bool
    var body: some View {
        let w = a.words, c = a.lookBack(span), r = span.range(a.today), out = a.records.latestLabs.values.filter { [.above, .below].contains($0.value.place) }.sorted { $0.value.printedName < $1.value.printedName }, meds = a.records.medicines.filter { $0.to == nil }
        VStack(alignment: .leading, spacing: 14) {
            Text("My health, one \(span.rawValue)").font(.system(size: 26, weight: .bold))
            Text("\(w.dateYear(Day(r.now.lowerBound))) to \(w.dateYear(Day(r.now.upperBound)))" + (example ? ". Example, a made-up person." : "")).font(.system(size: 13)).foregroundStyle(.gray)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
                GridRow { Text(""); Text("This \(span.rawValue)"); Text("The \(span.rawValue) before") }.font(.system(size: 11, weight: .semibold)).foregroundStyle(.gray)
                ForEach(c) { x in GridRow { Text(w.topicName(x.topic)); Text(w.topicValue(x.topic, x.now)).bold(); Text(x.before.map { w.topicValue(x.topic, $0) } ?? "No data") }.font(.system(size: 13)); Divider() }
            }
            if !a.data.pressure.isEmpty, a.records.follows(.pressure), let p = a.data.pressure.last { Text("Blood pressure: \(w.number(p.upper)) over \(w.number(p.lower)), \(w.dateYear(Day(p.at, a.calendar)))").font(.system(size: 13)) }
            if !out.isEmpty { Text("Lab results outside the lab’s range").font(.system(size: 15, weight: .bold)); ForEach(out, id: \.value.id) { d, v in Text("\(v.printedName): \(w.number(v.value, v.value < 10 ? 1 : 0)) \(v.unit), \(w.dateYear(d)). \(a.rangeLine(v))").font(.system(size: 12)) } }
            if !meds.isEmpty { Text("Medicines and supplements").font(.system(size: 15, weight: .bold)); ForEach(meds) { Text([$0.name, $0.amount].filter { !$0.isEmpty }.joined(separator: ", ")).font(.system(size: 12)) } }
            Text("Made on an iPhone with PulseCore from a watch, a phone and typed-in notes. Recovery is an estimate, not a medical measurement.").font(.system(size: 10)).foregroundStyle(.gray).padding(.top, 8)
        }.padding(48).frame(maxWidth: .infinity, alignment: .leading).background(.white).foregroundStyle(.black)
    }
}

struct YearsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today
        let sleep = months(a.sleep.recent(365 * 8, upTo: t).map { ($0.day, $0.asleep) }, 8), rest = months((a.data.series(.restingHeart, t - 365 * 8, t)).map { ($0.day, $0.value) }, 8), fit = months(a.data.series(.fitness, t - 365 * 8, t).map { ($0.day, $0.value) }, 1)
        SubjectPage(tone: .look, title: "Over the years") {
            if sleep.count >= 3 {
                let best = sleep.max { $0.value < $1.value }!
                HeroTitle("You slept most in \(Words.months[best.key.month - 1])"); HeroText("Each square is one month. Brighter means more sleep a night.")
                YearHeat(values: sleep, words: w) { w.hm($0) }.padding(.top, 18)
            } else { HeroTitle("This grows with time"); HeroText("After three months you’ll see how your sleep moves through the year.") }
        } cards: {
            if rest.count >= 3, let f = rest.min(by: { $0.key < $1.key }), let l = rest.max(by: { $0.key < $1.key }) { let d = l.value - f.value; Card(tone: .heart, icon: "heart.fill", label: "Resting heart rate", title: abs(d) < 1.5 ? "Steady since \(Words.months[f.key.month - 1]) \(String(f.key.year))" : "\(w.number(abs(d))) beats \(d < 0 ? "lower" : "higher") than in \(Words.months[f.key.month - 1]) \(String(f.key.year))", to: .heart(t)) { Spark(values: rest.sorted { $0.key < $1.key }.map(\.value), tone: .heart).frame(height: 70) } }
            if fit.count >= 3, let f = fit.min(by: { $0.key < $1.key }), let l = fit.max(by: { $0.key < $1.key }) { let d = l.value - f.value; Card(tone: .training, icon: "lungs.fill", label: "Fitness", title: abs(d) < 0.8 ? "Holding steady" : "\(d > 0 ? "Up" : "Down") from \(w.number(f.value, 1)) to \(w.number(l.value, 1))", to: .fitness) { Spark(values: fit.sorted { $0.key < $1.key }.map(\.value), tone: .training).frame(height: 70) } }
            let far = Dictionary(grouping: a.data.workouts.filter { ($0.km ?? 0) > 0 }, by: \.activity).compactMap { $0.value.max { ($0.km ?? 0) < ($1.km ?? 0) } }.filter { [.run, .walk, .hike, .cycle, .swim].contains($0.activity) }.sorted { ($0.km ?? 0) > ($1.km ?? 0) }
            if !far.isEmpty { Group_(title: "Your longest") { ForEach(far) { x in NavigationLink(value: Route.workout(x.id)) { Row(icon: x.activity.symbol, tint: Tone.training.text, title: "\(w.activity(x.activity)), \(w.distance(x.km ?? 0))", detail: w.dateYear(Day(x.start, a.calendar))) }.buttonStyle(.plain) } } }
            if let last = [t - 365, t - 364].first(where: { a.sleep[$0] != nil || a.activeMinutes($0) > 0 }) { Card(tone: .look, icon: "clock.arrow.circlepath", label: "A year ago", title: [a.sleep[last].map { "You slept \(w.hm($0.asleep))" }, a.workouts(on: last).max { $0.minutes < $1.minutes }.map { "\(a.sleep[last] == nil ? "Your" : "and your") \(w.activity($0.activity).lowercased()) took \(w.hm($0.minutes))" }].compactMap { $0 }.joined(separator: " "), to: .day(last)) { EmptyView() } }
        }
    }
    private func months(_ v: [(Day, Double)], _ need: Int) -> [Day: Double] { Dictionary(grouping: v) { $0.0.monthStart }.filter { $0.value.count >= need }.mapValues { Stats.mean($0.map(\.1)) } }
}
struct YearHeat: View {
    let values: [Day: Double], words: Words, show: (Double) -> String
    var body: some View {
        let y = Set(values.keys.map(\.year)).sorted(), lo = values.values.min() ?? 0, hi = values.values.max() ?? 1, best = values.max { $0.value < $1.value }?.key, least = values.min { $0.value < $1.value }?.key
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) { Color.clear.frame(width: 38, height: 1); ForEach(0..<12, id: \.self) { Text(Words.months[$0].prefix(1)).font(.caption2.weight(.semibold)).opacity(0.86).frame(maxWidth: .infinity) } }
            ForEach(y, id: \.self) { k in HStack(spacing: 4) { Text(String(k)).font(.caption.weight(.semibold)).frame(width: 38, alignment: .leading); ForEach(1...12, id: \.self) { n in let d = Day(year: k, month: n, day: 1), v = values[d]
                RoundedRectangle(cornerRadius: 7, style: .continuous).fill(v.map { AnyShapeStyle(Color(hex: 0x1A4F7A).mix(with: Color(hex: 0xBFF6E0), by: ($0 - lo) / max(1e-6, hi - lo))) } ?? AnyShapeStyle(.white.opacity(0.07))).frame(height: 40).overlay { if d == best || d == least { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.white, lineWidth: 2) } }.accessibilityLabel(v.map { "\(Words.months[n - 1]) \(k): \(show($0))" } ?? "") } } }
            if let b = best, let l = least { HStack { Text("Most: \(show(values[b]!)), \(Words.months[b.month - 1])"); Spacer(); Text("Least: \(show(values[l]!)), \(Words.months[l.month - 1])") }.font(.footnote.weight(.semibold)).padding(.top, 6) }
        }.dynamicTypeSize(...DynamicTypeSize.large)
    }
}

// MARK: Ask

/// Apple's own model on the phone. It may only choose a known question or reword a finished answer. It never works anything out.
enum Rephrase {
    static var available: Bool { if case .available = SystemLanguageModel.default.availability { true } else { false } }
    static func friendlier(_ a: AskAnswer, to q: String) async -> String? {
        guard available, !a.lines.isEmpty, !a.basis.isEmpty else { return nil }
        let s = LanguageModelSession(instructions: "You reword a finished answer in one or two short, warm, plain sentences for the person who asked. Use only what the answer says. Keep every number exactly as it is written. Add no advice, no reasons, no numbers and nothing medical.")
        guard let r = try? await s.respond(to: "Question: \(q)\nAnswer: \(a.title). \(a.lines.joined(separator: " "))", options: GenerationOptions(temperature: 0.2)) else { return nil }
        let t = r.content.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "—", with: ", ").replacingOccurrences(of: "–", with: "-")
        return a.accepts(t) ? t : nil
    }
    static func closest(_ q: String, _ known: [String]) async -> String? {
        guard available else { return nil }
        let s = LanguageModelSession(instructions: "You match a question to a list. Reply with only the number of the question that means the same, or 0 if none does.")
        guard let r = try? await s.respond(to: "Question: \(q)\n" + known.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"), options: GenerationOptions(temperature: 0)) else { return nil }
        let n = Int(r.content.filter(\.isNumber)) ?? 0
        return known.indices.contains(n - 1) ? known[n - 1] : nil
    }
}
struct AskView: View {
    @Environment(AppModel.self) private var m
    struct Item: Identifiable { let id = UUID(); var q: String; var a: AskAnswer; var warm: String? }
    @State private var text = ""
    @State private var items: [Item] = []
    @State private var thinking = false
    @FocusState private var typing: Bool
    var body: some View {
        ScrollViewReader { p in
            PageScroll {
                VStack(alignment: .leading, spacing: 16) {
                    if items.isEmpty {
                        VStack(alignment: .leading, spacing: 6) { Text("What would you like to know?").font(.title.weight(.bold)); Text("Answers come from your own data, and never leave this iPhone.").font(.callout).foregroundStyle(Ink.sub) }.padding(.horizontal, 4)
                        VStack(spacing: 10) { ForEach(Array(zip(Analysis.starterQuestions, looks)), id: \.0) { q, l in Button { ask(q) } label: { HStack(spacing: 14) { Image(systemName: l.0).font(.body.weight(.semibold)).foregroundStyle(l.1.darkInk ? Color(hex: 0x231500) : .white).frame(width: 42, height: 42).background(l.1.darkInk ? AnyShapeStyle(l.1.mark) : AnyShapeStyle(l.1.field), in: .rect(cornerRadius: 13, style: .continuous)); Text(q).font(.body.weight(.semibold)).foregroundStyle(Ink.main).multilineTextAlignment(.leading); Spacer(minLength: 0); Chevron() }.padding(10).padding(.trailing, 8).background(Ink.card, in: .rect(cornerRadius: 22, style: .continuous)) }.buttonStyle(CardPress()).accessibilityIdentifier("ask-\(q)") } }
                    }
                    ForEach(items) { x in
                        Text(x.q).font(.body.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 11).background(Tone.pattern.field, in: .rect(cornerRadius: 20, style: .continuous)).frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 50).id(x.id)
                        VStack(alignment: .leading, spacing: 12) {
                            Text(x.a.title).font(.title3.weight(.semibold)).foregroundStyle(Ink.main).accessibilityIdentifier("answer")
                            if let t = x.warm { Text(t).foregroundStyle(Ink.main) } else { ForEach(x.a.lines, id: \.self) { Text($0).foregroundStyle(Ink.main) } }
                            if let g = x.a.go, let n = x.a.goName { Button(n) { follow(g) }.buttonStyle(QuietButton()).accessibilityIdentifier("answerGo") }
                            if !x.a.basis.isEmpty { Text(x.a.basis + (x.warm == nil ? "" : " Worded by your iPhone.")).font(.footnote).foregroundStyle(Ink.sub) }
                        }.fixedSize(horizontal: false, vertical: true).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
                    }
                    if thinking { ProgressView().padding(.leading, 8) }
                    if let l = items.last, !l.a.next.isEmpty { FlowLayout { ForEach(l.a.next, id: \.self) { q in Button { ask(q) } label: { Pill(text: q) }.buttonStyle(.plain) } } }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
            }
            .onChange(of: items.count) { if let l = items.last { withAnimation { p.scrollTo(l.id, anchor: .top) } } }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 8) {
                TextField("Ask about your body", text: $text).focused($typing).submitLabel(.send).onSubmit { ask(text) }.padding(.horizontal, 18).frame(minHeight: 50).accessibilityIdentifier("askField")
                Button { ask(text) } label: { Image(systemName: "arrow.up").font(.headline).foregroundStyle(Ink.page).frame(width: 40, height: 40).background(Ink.main, in: .circle) }.disabled(text.trimmingCharacters(in: .whitespaces).isEmpty).opacity(text.isEmpty ? 0.35 : 1).padding(.trailing, 5).accessibilityLabel("Ask")
            }.glassEffect(.regular.interactive(), in: .capsule).padding(.horizontal, 16).padding(.bottom, 8)
        }
        .background { Ink.page.overlay(alignment: .top) { LinearGradient(colors: [Tone.pattern.mark.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom).frame(height: 360) }.ignoresSafeArea() }
        .navigationTitle("Ask").navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        .onAppear { if let q = Launch.question, items.isEmpty { items = [.init(q: q, a: m.a.ask(q))] } }
        #endif
        .toolbar { if !items.isEmpty { ToolbarItem(placement: .topBarTrailing) { Button("Start over") { items = [] } } } }
    }
    private var looks: [(String, Tone)] { [("leaf.fill", .recovery), ("moon.stars.fill", .sleep), ("sparkle.magnifyingglass", .pattern), ("bed.double.fill", .sleep), ("heart.fill", .heart), ("figure.run", .training), ("calendar", .look), ("waveform.path.ecg", .heart)] }
    private func ask(_ q: String) {
        let q = q.trimmingCharacters(in: .whitespacesAndNewlines); guard !q.isEmpty else { return }
        text = ""; typing = false
        let a = m.a, ai = m.records.settings.useAppleModel && Rephrase.available
        thinking = true
        Task {
            // Some questions look through every pattern, so the answer is worked out away from the screen.
            let first = await Task.detached(priority: .userInitiated) { a.ask(q) }.value
            guard ai else { items.append(.init(q: q, a: first)); thinking = false; return }
            var r = first
            if first.basis.isEmpty, first.go == nil, first.title.hasPrefix("I can’t answer"), let k = await Rephrase.closest(q, Analysis.starterQuestions) { r = await Task.detached(priority: .userInitiated) { a.ask(k) }.value }
            items.append(.init(q: q, a: r)); thinking = false
            let id = items.last!.id
            if let t = await Rephrase.friendlier(r, to: q), let i = items.firstIndex(where: { $0.id == id }) { items[i].warm = t }
        }
    }
    private func follow(_ g: AskAnswer.Go) {
        if g == .checkIn { m.sheet = .checkIn(m.today) } else if g == .training { m.go(.training) } else if let r = g.route(m.today) { m.paths[.ask, default: []].append(r) }
    }
}
