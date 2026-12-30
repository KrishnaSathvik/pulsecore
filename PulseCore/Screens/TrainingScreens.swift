import SwiftUI
import Charts
import PulseEngine

struct TrainingView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, wk = days(t - 6, t).map { EffortWeek.D(day: $0, effort: a.effort(on: $0)) }, sum = (0..<4).map { i in wk.reduce(0) { $0 + $1.effort[i] } }, all = sum.reduce(0, +), rest = wk.dropLast().filter { $0.total == 0 }.count
        SubjectPage(tone: .training, title: "Training") {
            if a.data.workouts.isEmpty {
                HeroTitle("No workouts yet"); HeroText("Record one here, on your watch, or in any app that saves to Apple Health.")
                Button("Start a workout") { m.sheet = .start }.buttonStyle(FieldButton()).padding(.top, 18)
            } else {
                HeroNumber(value: all >= 60 && all.truncatingRemainder(dividingBy: 60) < 1 ? w.longHM(all) : w.hm(all), unit: "in the last 7 days")
                HeroText(all == 0 ? w.effortTitle(sum) : w.effortTitle(sum) + (rest == 0 ? ", with no full rest day." : rest == 1 ? ", with one full rest day." : ", with \(rest) full rest days."))
                EffortWeek(days: wk, today: t, words: w).padding(.top, 14)
                HeroNote("Easy means you could still chat while moving.")
            }
        } cards: {
            if m.workout.running { Button { m.sheet = .live } label: { Row(icon: m.workout.activity?.symbol ?? "figure.run", tint: Tone.training.text, title: "Workout under way", detail: "Tap to go back to it") }.buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 8).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)) }
            Tip(id: "training", text: "Workouts from your watch and other apps show up here by themselves. Tap + to start one now or add an old one.")
            if !a.data.workouts.isEmpty {
                if let b = a.loadBalance { Card(tone: .training, icon: "scalemass.fill", label: "This week next to your last four", title: w.loadTitle(b), note: b.word == .muchMore ? "A big jump. An easier day or two can help you keep it up." : b.word == .lighter ? "Lighter weeks help your body catch up." : "Steady is a good way to get fitter.") { LoadDial(ratio: b.ratio) } }
                if let r = a.data.workouts.last(where: { $0.activity == .run && $0.pace.count > 8 && $0.heart.contains { $0 > 0 } }) {
                    Card(tone: .training, icon: "figure.run", label: "\(w.when(Day(r.start, a.calendar), today: t)): \(w.distance(r.km ?? 0)) in \(w.number(r.minutes)) min", title: WorkoutView.runTitle(r), to: .workout(r.id)) { PaceAndHeart(workout: r, words: w) }
                } else if let l = a.data.workouts.last { Card(tone: .training, icon: l.activity.symbol, label: "Last workout", title: "\(l.name ?? w.activity(l.activity)), \(w.hm(l.minutes))", to: .workout(l.id)) { EmptyView() } }
            }
            let lifts = m.records.lifts.filter { t - Day($0.start, a.calendar) < 7 }
            Group_ {
                if !a.data.workouts.isEmpty { row(.workouts, "calendar", "All workouts", WorkoutsView.active(a) ?? w.count(a.data.workouts.count, "workout"), "allWorkouts") }
                row(.strength, "dumbbell.fill", "Strength", m.records.lifts.isEmpty ? "Log your lifts and see what gets stronger" : lifts.isEmpty ? "No lifting in the last 7 days" : "\(w.count(Strength.sets(lifts, m.records.exercise).values.reduce(0, +), "set")) in the last 7 days", "strength")
                row(.fitness, "lungs.fill", "Fitness", a.data.latest(.fitness, upTo: t) == nil ? "Needs a few outdoor walks or runs with a watch" : a.ask("Is my fitness changing?").title, "fitness")
            }
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { m.sheet = .add } label: { Image(systemName: "plus").foregroundStyle(.white) }.accessibilityLabel("Start or add a workout").accessibilityIdentifier("addWorkout") } }
    }
    private func row(_ r: Route, _ s: String, _ t: String, _ d: String, _ id: String) -> some View { NavigationLink(value: r) { Row(icon: s, tint: Tone.training.text, title: t, detail: d) }.buttonStyle(.plain).accessibilityIdentifier(id) }
}
struct FieldButton: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.font(.headline).foregroundStyle(.black).padding(.horizontal, 24).frame(minHeight: 50).background(.white, in: .capsule).opacity(c.isPressed ? 0.8 : 1) } }

/// A half dial: lighter on the left, much more on the right.
struct LoadDial: View {
    let ratio: Double
    var body: some View {
        let k = min(1, max(0, (ratio - 0.3) / 1.7))
        ZStack(alignment: .bottom) {
            Canvas { c, z in
                let mid = CGPoint(x: z.width / 2, y: z.height - 12), r = min(z.width / 2 - 16, z.height - 26)
                let zones: [(Double, Double, Color)] = [(0, 0.255, Tone.training.soft.opacity(0.55)), (0.27, 0.55, Tone.training.mark), (0.565, 0.755, Ink.mid), (0.77, 1, Ink.low)]
                for (a, b, col) in zones { var p = Path(); p.addArc(center: mid, radius: r, startAngle: .degrees(180 + a * 180), endAngle: .degrees(180 + b * 180), clockwise: false); c.stroke(p, with: .color(col), style: .init(lineWidth: 20, lineCap: .butt)) }
                let an = Double.pi * (1 + k), e = CGPoint(x: mid.x + (r - 22) * cos(an), y: mid.y + (r - 22) * sin(an)); var n = Path(); n.move(to: mid); n.addLine(to: e)
                c.stroke(n, with: .color(Ink.main), style: .init(lineWidth: 5, lineCap: .round)); c.fill(Path(ellipseIn: .init(x: mid.x - 8, y: mid.y - 8, width: 16, height: 16)), with: .color(Ink.main))
            }.frame(height: 142)
            HStack { Text("Lighter"); Spacer(); Text("A lot more") }.font(.footnote.weight(.medium)).foregroundStyle(Ink.sub).offset(y: 14)
            Text("Usual").font(.footnote.weight(.semibold)).foregroundStyle(Ink.main).offset(x: -32, y: -140)
        }.padding(.bottom, 14).padding(.top, 24).accessibilityHidden(true)
    }
}

// MARK: All workouts, one workout

struct WorkoutsView: View {
    @Environment(AppModel.self) private var m
    @State private var only: Activity?
    static func minutes(_ a: Analysis) -> [Day: Double] { a.data.workouts.reduce(into: [Day: Double]()) { $0[Day($1.start, a.calendar), default: 0] += $1.minutes } }
    /// "You’re active 4 to 5 days a week", once there are enough weeks to say so.
    static func active(_ a: Analysis) -> String? {
        let min = minutes(a), t = a.today, p = (1...14).map { k in days(t.weekStart - k * 7, t.weekStart - k * 7 + 6).filter { (min[$0] ?? 0) >= 10 }.count }, x = p.filter { $0 > 0 }.map(Double.init)
        guard x.count >= 4 else { return nil }
        let l = Int(Stats.quantile(x, 0.15)), h = Int(Stats.quantile(x, 0.85)); return l == h ? "You’re active \(l) days a week" : "You’re active \(l) to \(h) days a week"
    }
    var body: some View {
        let a = m.a, w = a.words, all = a.data.workouts.reversed().filter { only == nil || $0.activity == only }, kinds = Dictionary(grouping: a.data.workouts, by: \.activity).sorted { $0.value.count > $1.value.count }.prefix(6).map(\.key), groups = Dictionary(grouping: all.prefix(120)) { Day($0.start, a.calendar).monthStart }.sorted { $0.key > $1.key }
        PlainPage(title: "All workouts", wash: .training) {
            if a.data.workouts.isEmpty { NotYet(title: "No workouts yet", text: "Workouts from your watch and other apps show up here.", icon: "figure.run", action: ("Start a workout", { m.sheet = .start })) }
            else if only == nil { Card(tone: .training, icon: "calendar", label: "Since " + Words.months[(a.today.weekStart - 15 * 7).month - 1], title: Self.active(a) ?? "Your active days", note: "A rest day is part of training.") { ActiveCalendar(minutes: Self.minutes(a), today: a.today, words: w) } }
            if kinds.count > 1 { FlowLayout { Button { only = nil } label: { Pill(text: "All", on: only == nil, tone: .training) }; ForEach(kinds, id: \.self) { k in Button { only = k } label: { Pill(text: w.choice(k), icon: k.symbol, on: only == k, tone: .training) } } }.buttonStyle(.plain) }
            ForEach(groups, id: \.key) { d, l in
                Group_(title: "\(Words.months[d.month - 1]) \(d.year)") { ForEach(l) { x in NavigationLink(value: Route.workout(x.id)) { Row(icon: x.activity.symbol, tint: Tone.training.text, title: x.name ?? w.activity(x.activity), detail: "\(w.weekday(Day(x.start, a.calendar)).prefix(3)), \(w.date(Day(x.start, a.calendar)))" + (x.km.map { ", \(w.distance($0))" } ?? "")) { HStack(spacing: 8) { Text(w.hm(x.minutes)).font(.subheadline.weight(.semibold)); Chevron() } } }.buttonStyle(.plain) } }
            }
        }
    }
}

struct WorkoutView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    static func runTitle(_ r: Workout) -> String {
        let h = r.heart.filter { $0 > 0 }, p = r.pace.filter { $0 > 0 }, k = max(1, h.count / 3), up = Stats.mean(Array(h.suffix(k))) - Stats.mean(Array(h.dropFirst(2).prefix(k))), q = max(1, p.count / 3), slow = (Stats.mean(Array(p.suffix(q))) - Stats.mean(Array(p.prefix(q)))) / max(0.1, Stats.mean(p))
        if abs(slow) < 0.035 { return up > 6 ? "You held your pace while your heart worked harder" : "Steady from start to finish" }
        return slow < 0 ? "You got faster as you went" : "You slowed down toward the end"
    }
    var body: some View {
        let a = m.a, w = a.words, x = a.data.workouts.first { $0.id == id } ?? m.workout.finished.flatMap { $0.id == id ? $0 : nil }
        SubjectPage(tone: .training, title: x.map { $0.name ?? w.activity($0.activity) } ?? "Workout") {
            if let x {
                let d = Day(x.start, a.calendar)
                Text(w.when(d, today: a.today) + ", " + w.time(x.start)).font(.subheadline.weight(.semibold)).opacity(0.88)
                if x.minutes < 1 { HeroTitle("Under a minute") } else if let k = x.km, w.distanceValue(k) >= 0.05 { HeroNumber(value: w.number(w.distanceValue(k), 1), unit: "\(w.metric ? "km" : "miles") in \(w.number(x.minutes)) min") } else { HeroNumber(value: w.hm(x.minutes)) }
                HeroText(story(x, a, w))
                if x.minutes >= 3, let e = a.effort(x) { EffortStrip(workout: x, limits: a.limits).padding(.top, 18); EffortKey(effort: e, onField: true).padding(.top, 14) }
            } else { HeroTitle("This workout is gone"); HeroText("It may have been deleted in Apple Health.") }
        } cards: {
            if let x {
                HowHard(workout: x)
                if x.pace.count > 6, x.heart.contains(where: { $0 > 0 }), x.activity == .run || x.activity == .hike || x.activity == .walk {
                    Card(tone: .training, icon: "speedometer", label: "Pace and heart rate", title: Self.runTitle(x), note: "Your heart often speeds up over time, even when your legs don’t. That’s common.") { PaceAndHeart(workout: x, words: w) }
                } else if x.heart.filter({ $0 > 0 }).count > 5 {
                    let st = x.minutes / Double(max(1, x.heart.count))
                    Card(tone: .heart, icon: "heart.fill", label: "Heart rate", title: "Up to \(Int(x.topHeart ?? 0)) beats a minute") { HeartLine(x: x.heart.indices.map { Double($0) * st }, heart: x.heart, end: x.minutes, top: Int(x.topHeart ?? 0), height: 170) { "\(Int($0)) min" } }
                }
                let same = a.data.workouts.filter { $0.activity == x.activity && $0.id != x.id && $0.start < x.start }.suffix(10)
                if same.count >= 4, x.minutes >= 5 { Card(tone: .training, icon: "arrow.left.arrow.right", label: "Next to your last \(same.count)", title: compare(x, Array(same), a, w)) { VStack(spacing: 14) { ForEach(rows(x, Array(same), a, w), id: \.0) { r in VStack(spacing: 5) { HStack { Text(r.0).foregroundStyle(Ink.sub); Spacer(); Text(r.4).fontWeight(.semibold).foregroundStyle(Ink.main) }.font(.subheadline); RangeBar(low: r.1, high: r.2, value: r.3, tone: .training) }.accessibilityElement(children: .combine) } } } }
                if let l = m.records.lifts.first(where: { abs($0.start.timeIntervalSince(x.start)) < 3600 }) { Card(tone: .training, icon: "dumbbell.fill", label: "What you lifted", title: "\(w.count(l.entries.flatMap(\.sets).filter(\.done).count, "set")) of \(w.count(l.entries.count, "exercise"))") { VStack(spacing: 10) { ForEach(l.entries) { e in NavigationLink(value: Route.exercise(e.exercise)) { HStack { Text(m.records.exercise(e.exercise)?.name ?? "").foregroundStyle(Ink.main); Spacer(); Text(lift(e, w)).foregroundStyle(Ink.sub) }.font(.subheadline).contentShape(.rect) }.buttonStyle(.plain) } } } }
                let run = more(x, w), s = x.pace.count > 6 && [.run, .hike, .walk].contains(x.activity) ? Training.splits(x, unitKm: w.unitKm) : []
                if !run.isEmpty || s.count >= 2 {
                    Fold(title: "More from this workout", detail: ((s.count >= 2 ? ["Time for each \(w.distanceUnit)"] : []) + run.map(\.0)).prefix(3).joined(separator: ", "), icon: "ruler.fill", tone: .training) {
                        if s.count >= 2 { Card(tone: .training, icon: "ruler.fill", label: "Each \(w.distanceUnit)", title: s.filter { $0.part >= 0.99 }.min { $0.minutes < $1.minutes }.map { "Fastest was \(w.distanceUnit) \($0.n)" }, note: "Time for each \(w.distanceUnit), then your heart rate.") { SplitBars(splits: s, words: w) } }
                        if !run.isEmpty { Group_(note: x.source.isEmpty ? nil : "Recorded by \(x.source).") { ForEach(run, id: \.0) { r in Row(title: r.0) { Text(r.1).font(.headline) } } } }
                    }
                }
                if m.records.addedWorkouts.contains(where: { $0.id == x.id }) { Button("Delete this workout", role: .destructive) { m.change { $0.addedWorkouts.removeAll { $0.id == x.id } }; if !m.paths[m.tab, default: []].isEmpty { m.paths[m.tab]!.removeLast() } }.buttonStyle(QuietButton()) }
            }
        }
    }
    private func lift(_ e: LiftEntry, _ w: Words) -> String { let s = e.sets.filter(\.done); guard let t = s.max(by: { $0.kg < $1.kg }) else { return "" }; return t.kg == 0 ? "\(s.count) × \(t.reps)" + (e.exercise == "plank" ? " sec" : "") : "\(s.count) × \(t.reps) at \(w.weight(t.kg, places: 0))" }
    private func more(_ x: Workout, _ w: Words) -> [(String, String)] {
        var r: [(String, String)] = []
        if let v = x.cadence { r.append(("Steps a minute", w.number(v))) }
        if let v = x.stride { r.append(("Step length", w.length(v * 100))) }
        if let v = x.climb { r.append(("Climbed", w.metric ? "\(w.number(v)) m" : "\(w.number(v * 3.281)) ft")) }
        if let v = x.kcal { r.append(("Energy used", "\(w.number(v)) calories")) }
        return r
    }
    private func story(_ x: Workout, _ a: Analysis, _ w: Words) -> String {
        if x.minutes < 3 { return "Too short to say how hard it was." }
        var s: [String] = []
        if let e = a.effort(x) { let t = max(1, e.reduce(0, +)); s.append(e[0] / t > 0.6 ? "Mostly easy." : (e[2] + e[3]) / t > 0.35 ? "A hard one." : "A solid, steady effort.") }
        if let h = x.averageHeart { s.append("Your heart averaged \(w.number(h)) beats a minute.") }
        return s.joined(separator: " ")
    }
    private func rows(_ x: Workout, _ o: [Workout], _ a: Analysis, _ w: Words) -> [(String, Double, Double, Double, String)] {
        var r: [(String, Double, Double, Double, String)] = []
        func add(_ n: String, _ f: (Workout) -> Double?, _ s: (Double) -> String) { guard let v = f(x) else { return }; let y = o.compactMap(f); guard y.count >= 4 else { return }; let l = Stats.quantile(y, 0.1), h = Stats.quantile(y, 0.9); if h > l { r.append((n, l, h, v, s(v))) } }
        add("Time", { $0.minutes }, { w.hm($0) }); add("Distance", { $0.km }, { w.distance($0) }); add("Average pace", { k in k.km.flatMap { [.run, .walk, .hike].contains(k.activity) ? k.minutes / $0 : nil } }, { w.pace($0) + " a \(w.distanceUnit)" }); add("Average heart rate", { $0.averageHeart }, { w.number($0) + " bpm" })
        return r
    }
    private func compare(_ x: Workout, _ o: [Workout], _ a: Analysis, _ w: Words) -> String {
        if let k = x.km, x.activity == .run { let p = x.minutes / k, y = o.compactMap { q in q.km.map { q.minutes / $0 } }; if let best = y.min(), p < best * 0.995 { return "Your fastest of the last \(o.count + 1)" }; if let f = o.compactMap(\.km).max(), k > f * 1.01 { return "Your longest of the last \(o.count + 1)" } }
        let r = rows(x, o, a, w); return r.allSatisfy { $0.3 >= $0.1 && $0.3 <= $0.2 } ? "Much like your others" : "A bit different from your others"
    }
}
/// Heart rate as colored columns: color is effort, height is heart rate.
struct EffortStrip: View {
    let workout: Workout, limits: HeartLimits
    var body: some View {
        let v = Training.bars(workout.heart, limits), all = v.compactMap { $0?.bpm }, lo = max(40, (all.min() ?? 60) - 25), hi = max(all.max() ?? 160, lo + 20)
        if !all.isEmpty {
            VStack(spacing: 6) {
                HStack(alignment: .bottom, spacing: 2) { ForEach(Array(v.enumerated()), id: \.offset) { _, b in let e = b?.effort.rawValue ?? 0, t = b.map { max(6, 130 * ($0.bpm - lo) / (hi - lo)) } ?? 3; Capsule().fill(LinearGradient(colors: [Ink.effort[e].0, Ink.effort[e].1], startPoint: .top, endPoint: .bottom)).opacity(b == nil ? 0.35 : 1).frame(maxWidth: .infinity).frame(height: t) } }.frame(height: 134, alignment: .bottom)
                HStack { Text("Start"); Spacer(); Text("\(Int(workout.minutes.rounded())) min") }.font(.caption.weight(.medium)).opacity(0.86)
            }.accessibilityElement(children: .ignore).accessibilityLabel("Heart rate through the workout, up to \(Int(hi))")
        }
    }
}
struct HowHard: View {
    @Environment(AppModel.self) private var m
    let workout: Workout
    var body: some View {
        let v = m.records.workoutFelt[workout.id] ?? workout.felt
        Card(tone: .training, icon: "hand.thumbsup.fill", label: "How hard did it feel?", title: v.map { [2: "Easy", 5: "Medium", 7: "Hard", 9: "Very hard"][nearest($0)]! } ?? "Your answer counts as much as your heart rate") {
            HStack(spacing: 6) { ForEach([(2, "Easy"), (5, "Medium"), (7, "Hard"), (9, "Very hard")], id: \.0) { n, l in let on = v.map { abs($0 - n) <= 1 && nearest($0) == n } ?? false; Button { m.change { $0.workoutFelt[workout.id] = n } } label: { Text(l).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(on ? .white : Ink.main).background(on ? AnyShapeStyle(Tone.training.field) : AnyShapeStyle(Ink.track), in: .rect(cornerRadius: 14, style: .continuous)) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []) } }.drawnText()
        }
    }
    private func nearest(_ v: Int) -> Int { [2, 5, 7, 9].min { abs($0 - v) < abs($1 - v) }! }
}

// MARK: Starting and adding

struct AddWorkoutView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        SheetFrame(title: "Add a workout") {
            big("figure.run", "Start a workout", "Walk, run, ride and more, recorded by this iPhone", "startWorkout") { m.sheet = .start }
            big("dumbbell.fill", "Strength", "Write down sets as you do them", "startLift") { m.sheet = .lift(nil) }
            big("clock.arrow.circlepath", "Add a past workout", "Something you did without your watch", "addPast") { m.sheet = .past }
        }.presentationDetents([.medium, .large])
    }
    private func big(_ s: String, _ t: String, _ d: String, _ id: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { HStack(spacing: 14) { Image(systemName: s).font(.title2.weight(.semibold)).foregroundStyle(.white).frame(width: 56, height: 56).background(Tone.training.field, in: .rect(cornerRadius: 17, style: .continuous)); VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline).foregroundStyle(Ink.main); Text(d).font(.subheadline).foregroundStyle(Ink.sub).multilineTextAlignment(.leading) }; Spacer(minLength: 0); Chevron() }.padding(14).background(Ink.card, in: .rect(cornerRadius: 24, style: .continuous)) }.buttonStyle(CardPress()).accessibilityIdentifier(id)
    }
}
struct StartWorkoutView: View {
    @Environment(AppModel.self) private var m
    private let list: [Activity] = [.walk, .run, .cycle, .hike, .intervals, .yoga, .functional, .row, .elliptical, .stairs, .dance, .wheelchair, .other]
    var body: some View {
        SheetFrame(title: "Start a workout") {
            Text("Heart rate shows up if your watch, earbuds or chest strap sends it to your iPhone.").font(.subheadline).foregroundStyle(Ink.sub)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) { ForEach(list, id: \.self) { k in
                Button { Task { await m.workout.begin(k, example: m.isExample); if m.workout.running { m.sheet = .live } } } label: { VStack(alignment: .leading, spacing: 14) { Image(systemName: k.symbol).font(.title.weight(.semibold)); Text(m.words.choice(k)).font(.headline).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(.white).padding(16).frame(maxWidth: .infinity, minHeight: 104, alignment: .leading).background(Tone.training.field, in: .rect(cornerRadius: 24, style: .continuous)) }.buttonStyle(CardPress()).disabled(m.workout.starting).accessibilityIdentifier("start-\(k.rawValue)")
            } }
            if m.workout.starting { HStack(spacing: 10) { ProgressView(); Text("Getting ready").font(.subheadline.weight(.medium)).foregroundStyle(Ink.sub) } }
            if let p = m.workout.problem { Text(p).font(.subheadline.weight(.medium)).foregroundStyle(Tone.heart.text) }
        }
    }
}
struct LiveWorkoutView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var ask = false
    var body: some View {
        let s = m.workout, w = m.words
        if let f = s.finished { NavigationStack { WorkoutView(id: f.id).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { s.finished = nil; dismiss() } } }.safeAreaInset(edge: .bottom) { if let c = s.cutAt { Label("PulseCore was closed at \(w.time(c)), so this workout is saved up to then.", systemImage: "info.circle.fill").font(.subheadline.weight(.medium)).foregroundStyle(Ink.main).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Ink.card, in: .rect(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.16), radius: 14, y: 4).padding(.horizontal, 16).padding(.bottom, 8) } }.navigationDestination(for: Route.self) { ScreenFor(route: $0) } } }
        else {
            VStack(spacing: 0) {
                HStack { Button { dismiss() } label: { Image(systemName: "chevron.down").font(.headline).frame(width: 44, height: 44).background(.white.opacity(0.18), in: .circle) }.accessibilityLabel("Hide. The workout keeps going."); Spacer(); Label(s.activity.map { w.activity($0) } ?? "", systemImage: s.activity?.symbol ?? "figure.run").font(.headline); Spacer(); Color.clear.frame(width: 44, height: 44) }
                Spacer(minLength: 8)
                EffortDial(share: s.heart.map { m.a.limits.share($0) } ?? 0, effort: s.effort, heart: s.heart)
                Spacer(minLength: 8)
                TimelineView(.periodic(from: .now, by: 1)) { c in Text(clock(s.elapsed(c.date))).font(.system(size: 64, weight: .bold)).monospacedDigit().contentTransition(.numericText()).opacity(s.paused ? 0.5 : 1).minimumScaleFactor(0.5).lineLimit(1) }.accessibilityLabel("Time")
                Text(s.paused ? "Paused" : " ").font(.headline)
                HStack { stat(w.number(w.distanceValue(s.km), 2), w.metric ? "km" : "miles"); stat(s.km > 0.05 ? w.pace(s.elapsed(.now) / 60 / s.km) : "–", "a \(w.distanceUnit)"); stat(w.number(s.kcal), "calories") }.padding(.top, 12)
                HStack(spacing: 3) { ForEach(Effort.allCases, id: \.self) { e in let t = max(1, s.seconds.reduce(0, +)); Capsule().fill(Ink.effort[e.rawValue].1).frame(width: max(5, 330 * s.seconds[e.rawValue] / t)) } }.frame(height: 10).padding(.top, 22).accessibilityHidden(true)
                if let p = s.problem { Text(p).font(.footnote).padding(.top, 10) }
                Spacer(minLength: 16)
                HStack(spacing: 12) {
                    Button { s.togglePause() } label: { Label(s.paused ? "Go on" : "Pause", systemImage: s.paused ? "play.fill" : "pause.fill").font(.headline).frame(maxWidth: .infinity, minHeight: 58).background(.white.opacity(0.2), in: .capsule) }.accessibilityIdentifier("pause")
                    Button { ask = true } label: { Label("Finish", systemImage: "stop.fill").font(.headline).foregroundStyle(.black).frame(maxWidth: .infinity, minHeight: 58).background(.white, in: .capsule) }.accessibilityIdentifier("finish")
                }
            }
            .foregroundStyle(.white).padding(.horizontal, 24).padding(.vertical, 12).frame(maxWidth: .infinity, maxHeight: .infinity).background(Tone.training.field)
            .confirmationDialog("Finish this workout?", isPresented: $ask, titleVisibility: .visible) { Button("Finish and save") { Task { await s.finish(); if s.finished == nil { dismiss() } } }; Button("Throw it away", role: .destructive) { Task { await s.throwAway(); dismiss() } }; Button("Keep going", role: .cancel) {} }
        }
    }
    private func clock(_ t: TimeInterval) -> String { let s = Int(max(0, t)); return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60) }
    private func stat(_ v: String, _ u: String) -> some View { VStack(spacing: 0) { Text(v).font(.title.weight(.bold)).monospacedDigit(); Text(u).font(.subheadline).opacity(0.88) }.frame(maxWidth: .infinity).accessibilityElement(children: .combine) }
}
struct EffortDial: View {
    let share: Double, effort: Effort?, heart: Double?
    var body: some View {
        ZStack {
            Canvas { c, z in
                let mid = CGPoint(x: z.width / 2, y: z.height / 2), r = min(z.width, z.height) / 2 - 16, cut = [0.0, 0.6, 0.75, 0.9, 1.0]
                for i in 0..<4 { let a = 140 + cut[i] * 260 + (i > 0 ? 2.5 : 0), b = 140 + cut[i + 1] * 260 - (i < 3 ? 2.5 : 0); var p = Path(); p.addArc(center: mid, radius: r, startAngle: .degrees(a), endAngle: .degrees(b), clockwise: false); c.stroke(p, with: .color(Ink.effort[i].1.opacity(effort?.rawValue == i ? 1 : 0.35)), style: .init(lineWidth: effort?.rawValue == i ? 24 : 15, lineCap: .round)) }
                if heart != nil { let a = (140 + min(1, share) * 260) * .pi / 180, p = CGPoint(x: mid.x + r * cos(a), y: mid.y + r * sin(a)); c.fill(Path(ellipseIn: .init(x: p.x - 13, y: p.y - 13, width: 26, height: 26)), with: .color(.white)); c.stroke(Path(ellipseIn: .init(x: p.x - 13, y: p.y - 13, width: 26, height: 26)), with: .color(Color(hex: 0x073F25)), lineWidth: 4) }
            }
            VStack(spacing: 0) { Image(systemName: "heart.fill").font(.title3).foregroundStyle(Color(hex: 0xFFA891)); Text(heart.map { "\(Int($0))" } ?? "–").font(.system(size: 72, weight: .bold)).monospacedDigit(); Text(effort?.name ?? "Waiting for heart rate").font(.headline) }
        }.frame(maxWidth: 290, maxHeight: 290).aspectRatio(1, contentMode: .fit).animation(.smooth, value: share).accessibilityElement(children: .combine)
    }
}
struct PastWorkoutView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var kind = Activity.walk
    @State private var at = Clock.now.addingTimeInterval(-3600)
    @State private var mins = 30
    @State private var felt = 5
    @State private var far = ""
    var body: some View {
        SheetFrame(title: "Past workout", done: "Save", action: save) {
            Group_ {
                Row(title: "What", stacks: true) { Picker("What", selection: $kind) { ForEach(Activity.allCases, id: \.self) { Text(m.words.choice($0)).tag($0) } }.labelsHidden().tint(Ink.act) }
                DatePicker("When", selection: $at, in: ...Date.now).frame(minHeight: 48)
                Stepper(value: $mins, in: 5...600, step: 5) { Row(title: "How long") { Text(m.words.hm(Double(mins))).font(.headline) } }
                if [.walk, .run, .hike, .cycle, .swim, .row, .wheelchair].contains(kind) { Row(title: "Distance", detail: "If you know it", stacks: true) { HStack(spacing: 4) { TextField("0", text: $far).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70).font(.headline); Text(m.words.metric ? "km" : "miles").foregroundStyle(Ink.sub) } } }
            }
            Text("How hard did it feel?").font(.headline)
            Segments(options: [(2, "Easy"), (5, "Medium"), (7, "Hard"), (9, "Very hard")], pick: $felt)
        }
    }
    private func save() {
        let k = Double(far.replacingOccurrences(of: ",", with: ".")).map { $0 * m.words.unitKm }
        m.change { $0.addedWorkouts.append(.init(activity: kind, start: at, minutes: Double(mins), km: k, felt: felt, source: "You")) }; m.say("Workout added"); dismiss()
    }
}

// MARK: Strength

struct StrengthView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, l = m.records.lifts, wk = l.filter { t - Day($0.start, a.calendar) < 7 }, ids = Dictionary(grouping: l.flatMap(\.entries), by: \.exercise).sorted { ($0.value.count, $1.key) > ($1.value.count, $0.key) }.map(\.key), shown = Array(ids.filter { now($0, l) != nil }.prefix(6))
        SubjectPage(tone: .training, title: "Strength") {
            if l.isEmpty { HeroTitle("A simple log for your lifts"); HeroText("Write down weight and reps. PulseCore shows what is getting stronger.") }
            else {
                let up = ids.filter { gain($0, l) > 0.02 }.count
                HeroTitle(up == 0 ? "Holding steady" : "\(w.count(up, "exercise is", "exercises are")) getting stronger")
                HeroText("Next to eight weeks ago.")
                VStack(spacing: 12) { ForEach(shown, id: \.self) { i in if let g = now(i, l) { NavigationLink(value: Route.exercise(i)) { GainRow(name: m.records.exercise(i)?.name ?? "", from: g.0, to: g.1, top: shown.compactMap { now($0, l)?.1 }.max() ?? 1, words: w) }.buttonStyle(.plain) } } }.padding(.top, 18)
                HeroNote("An estimate of the heaviest single lift, worked out from your sets.")
            }
            Button("Start lifting") { m.sheet = .lift(nil) }.buttonStyle(FieldButton()).padding(.top, 18).accessibilityIdentifier("startLifting")
        } cards: {
            if !m.records.routines.isEmpty { Group_(title: "Your plans") { ForEach(m.records.routines) { r in Button { m.sheet = .lift(r.name) } label: { Row(icon: "list.bullet", tint: Tone.training.text, title: r.name, detail: r.exercises.compactMap { m.records.exercise($0)?.name }.joined(separator: ", ")) { Image(systemName: "play.fill").foregroundStyle(Tone.training.text) } }.buttonStyle(.plain) } } }
            if !wk.isEmpty { Card(tone: .training, icon: "figure.strengthtraining.traditional", label: "Last 7 days", title: missing(wk), note: "Each block is one set.") { MuscleBars(sets: Strength.sets(wk, m.records.exercise)) } }
            if !l.isEmpty { Group_(title: "Past sessions") { ForEach(l.sorted { $0.start > $1.start }.prefix(8)) { s in NavigationLink(value: Route.workout(s.id)) { Row(icon: "dumbbell.fill", tint: Tone.training.text, title: s.name, detail: "\(w.when(Day(s.start, a.calendar), today: t)), \(w.count(s.entries.flatMap(\.sets).filter(\.done).count, "set"))") }.buttonStyle(.plain) } } }
        }
    }
    private func now(_ i: String, _ l: [LiftSession]) -> (Double, Double)? { let h = Strength.history(i, l).compactMap { p in p.best.map { (p.at, $0) } }; guard let e = h.last else { return nil }; let old = h.filter { $0.0 < e.0.addingTimeInterval(-50 * 86_400) }.last ?? h.first!; return (old.1, e.1) }
    private func gain(_ i: String, _ l: [LiftSession]) -> Double { now(i, l).map { ($0.1 - $0.0) / $0.0 } ?? 0 }
    private func missing(_ l: [LiftSession]) -> String { let s = Strength.sets(l, m.records.exercise), no = Muscle.allCases.filter { (s[$0] ?? 0) == 0 }; return no.isEmpty ? "Every part of your body got work" : no.count <= 2 ? "Everything but \(no.map(\.rawValue).joined(separator: " and "))" : most(s) }
    private func most(_ s: [Muscle: Int]) -> String { let k = s.values.max() ?? 0, n = Muscle.allCases.filter { (s[$0] ?? 0) == k }.map(\.rawValue); return n.count == 1 ? "Mostly \(n[0])" : "Mostly \(n.dropLast().joined(separator: ", ")) and \(n.last ?? "")" }
}
struct GainRow: View {
    let name: String, from: Double, to: Double, top: Double, words: Words
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack { Text(name).font(.subheadline.weight(.semibold)); Spacer(); Text(words.weight(to, places: 0)).font(.headline); Image(systemName: "chevron.right").font(.caption.weight(.bold)).opacity(0.7) }
            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.16)); Capsule().fill(Color(hex: 0xFFC93C)).frame(width: g.size.width * CGFloat(max(from, to) / top)); Capsule().fill(Color(hex: 0xCFF7DC)).frame(width: g.size.width * CGFloat(min(from, to) / top)) } }.frame(height: 13)
        }.contentShape(.rect).accessibilityElement(children: .ignore).accessibilityLabel("\(name), \(words.weight(to, places: 0)), was \(words.weight(from, places: 0))").accessibilityAddTraits(.isButton)
    }
}
struct ExerciseView: View {
    @Environment(AppModel.self) private var m
    let id: String
    var body: some View {
        let a = m.a, w = a.words, h = Strength.history(id, m.records.lifts), e = m.records.exercise(id), last = h.last
        SubjectPage(tone: .training, title: e?.name ?? "Exercise") {
            if let l = last, let b = l.best {
                HeroNumber(value: w.weight(b, places: 0), unit: "for one rep, estimated")
                HeroText("From \(w.weight(l.top.kg, places: 0)) for \(w.count(l.top.reps, "rep")) on \(w.date(Day(l.at, a.calendar))).")
                if h.count >= 3 { LiftSteps(points: h, words: w, cal: a.calendar).padding(.top, 14); HeroNote("Gold is your best so far. Going down now and then is normal.") }
            } else if let l = last { HeroNumber(value: "\(l.top.reps)", unit: e?.timed == true ? "seconds last time" : "reps last time"); if e?.timed != true { HeroText("The estimate for one rep needs added weight and 10 reps or fewer.") } }
            else { HeroTitle("Not done yet"); HeroText("Add it the next time you lift.") }
        } cards: {
            if let b = last?.best, m.records.follows(.weight), let kg = BodyMath.smooth(a.data.series(.weight, a.today - 60, a.today)).last?.value { Card(tone: .training, icon: "scalemass.fill", label: "Next to your body weight", title: "\(w.number(b / kg, 1)) times what you weigh") { EmptyView() } }
            if !h.isEmpty { Group_(title: "Every time") { ForEach(h.reversed().prefix(12)) { p in Row(title: p.top.kg == 0 ? w.count(p.top.reps, e?.timed == true ? "second" : "rep") : "\(w.weight(p.top.kg, places: 0)) for \(p.top.reps)", detail: w.when(Day(p.at, a.calendar), today: a.today)) { if p.volume > 0 { Text("\(w.number(w.weightValue(p.volume))) \(w.weightUnit) lifted in total").font(.footnote).foregroundStyle(Ink.sub) } } } } }
        }
    }
}

struct LiftView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    let plan: String?
    @State private var session = LiftSession(start: .now, minutes: 0, entries: [])
    @State private var choosing = false
    @State private var leaving = false
    @State private var ready = false
    @State private var saving = false
    @State private var gone = false
    @State private var rest: Date?
    var body: some View {
        NavigationStack {
            PageScroll {
                VStack(spacing: 14) {
                    if session.entries.isEmpty { NotYet(title: "Add your first exercise", text: "Last time’s weights are filled in for you. Tap the check when a set is done.", icon: "dumbbell.fill") }
                    ForEach($session.entries) { $e in ExerciseCard(entry: $e, last: last(e.exercise), done: { rest = .now }, remove: { session.entries.removeAll { $0.id == e.id } }) }
                    Button { choosing = true } label: { Label("Add an exercise", systemImage: "plus") }.buttonStyle(QuietButton()).accessibilityIdentifier("addExercise")
                }.padding(16)
            }
            .background(Ink.page).navigationTitle(session.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { if session.entries.contains(where: { $0.sets.contains(where: \.done) }) { leaving = true } else { m.store.keep(nil as KeptLifts?); dismiss() } } }
                ToolbarItem(placement: .confirmationAction) { Button("Finish") { saving = true }.disabled(!session.entries.contains { $0.sets.contains(where: \.done) }) }
            }
            .safeAreaInset(edge: .bottom) { if let r = rest { TimelineView(.periodic(from: .now, by: 1)) { c in HStack { Image(systemName: "timer"); Text("Resting \(Int(c.date.timeIntervalSince(r)) / 60):\(String(format: "%02d", max(0, Int(c.date.timeIntervalSince(r))) % 60))").monospacedDigit(); Spacer(); Button("Hide") { rest = nil } }.font(.headline).foregroundStyle(.white).padding(.horizontal, 20).frame(minHeight: 54).background(Tone.training.field, in: .capsule).padding(.horizontal, 16) } } }
            .sheet(isPresented: $choosing) { ChooseExerciseView { x in session.entries.append(.init(exercise: x, sets: fill(x))) } }
            .confirmationDialog("Leave without saving?", isPresented: $leaving, titleVisibility: .visible) { Button("Throw it away", role: .destructive) { m.store.keep(nil as KeptLifts?); dismiss() }; Button("Keep going", role: .cancel) {} }
            .confirmationDialog("How hard did it feel?", isPresented: $saving, titleVisibility: .visible) { ForEach([(2, "Easy"), (5, "Medium"), (7, "Hard"), (9, "Very hard")], id: \.0) { n, l in Button(l) { save(n) } } }
        }
        .interactiveDismissDisabled(!session.entries.isEmpty)
        // Every change is written down, so nothing is lost if the phone closes the app between two sets.
        .onChange(of: session) { _, s in if ready, !gone, !s.entries.isEmpty { m.store.keep(KeptLifts(session: s, last: m.now, example: m.isExample)) } }
        .onAppear { if !ready { ready = true; session.start = m.now; if let k = m.store.keptLifts, k.example == m.isExample { session = k.session } else if let p = m.records.routines.first(where: { $0.name == plan }) { session.name = p.name; session.entries = p.exercises.map { .init(exercise: $0, sets: fill($0)) } } } }
    }
    private func last(_ x: String) -> LiftEntry? { m.records.lifts.sorted { $0.start > $1.start }.lazy.compactMap { $0.entries.first { $0.exercise == x } }.first }
    private func fill(_ x: String) -> [LiftSet] { (last(x)?.sets.filter(\.done) ?? [LiftSet(kg: m.records.exercise(x)?.bodyweight == true ? 0 : 20, reps: m.records.exercise(x)?.timed == true ? 30 : 8)]).map { .init(kg: $0.kg, reps: $0.reps, done: false) } }
    private func save(_ felt: Int) {
        var s = session; s.minutes = KeptLifts(session: s, last: m.store.keptLifts?.last ?? m.now, example: false).minutes(finished: m.now); s.felt = felt
        s.entries = s.entries.compactMap { e in let d = e.sets.filter(\.done); return d.isEmpty ? nil : .init(id: e.id, exercise: e.exercise, sets: d) }
        m.change { r in r.lifts.append(s); if !r.routines.contains(where: { $0.name == s.name }), s.entries.count >= 2, s.name == "Strength" { r.routines.append(.init(name: "Plan \(r.routines.count + 1)", exercises: s.entries.map(\.exercise))) } }
        gone = true; m.store.keep(nil as KeptLifts?); m.say("Session saved"); dismiss()
    }
}
struct ExerciseCard: View {
    @Environment(AppModel.self) private var m
    @Binding var entry: LiftEntry
    let last: LiftEntry?, done: () -> Void, remove: () -> Void
    var body: some View {
        let w = m.words, x = m.records.exercise(entry.exercise), step = w.metric ? 2.5 : w.kg(5)
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text(x?.name ?? "").font(.title3.weight(.semibold)); Spacer(); Menu { Button("Remove", systemImage: "trash", role: .destructive, action: remove) } label: { Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 32) }.accessibilityLabel("More") }
            if let l = last?.sets.filter(\.done), let t = l.max(by: { $0.kg < $1.kg }) { Text("Last time: \(l.count) × \(t.reps)" + (x?.timed == true ? " sec" : "") + (t.kg > 0 ? " at \(w.weight(t.kg, places: 0))" : "")).font(.subheadline).foregroundStyle(Ink.sub) }
            ForEach(Array(entry.sets.enumerated()), id: \.element.id) { i, s in
                HStack(spacing: 8) {
                    Text("\(i + 1)").font(.subheadline.weight(.bold)).foregroundStyle(Ink.sub).frame(width: 18)
                    if x?.bodyweight != true || s.kg > 0 { nudge(w.number(w.weightValue(s.kg), w.metric && s.kg != s.kg.rounded() ? 1 : 0), w.weightUnit, "weight") { entry.sets[i].kg = max(0, s.kg + $0 * step) } }
                    nudge("\(s.reps)", x?.timed == true ? "sec" : "reps", x?.timed == true ? "seconds" : "reps") { entry.sets[i].reps = max(1, s.reps + Int($0) * (x?.timed == true ? 5 : 1)) }
                    Button { entry.sets[i].done.toggle(); if entry.sets[i].done { done() } } label: { Image(systemName: s.done ? "checkmark.circle.fill" : "circle").font(.title).foregroundStyle(s.done ? Tone.training.mark : Ink.axis).frame(width: 44, height: 44) }.accessibilityLabel("Set \(i + 1) done").accessibilityAddTraits(s.done ? .isSelected : []).accessibilityIdentifier("setDone")
                }
            }
            Button { let l = entry.sets.last; entry.sets.append(.init(kg: l?.kg ?? 20, reps: l?.reps ?? 8, done: false)) } label: { Label("Add a set", systemImage: "plus").font(.subheadline.weight(.semibold)).frame(minHeight: 40) }.tint(Tone.training.text)
        }.padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
    }
    private func nudge(_ v: String, _ u: String, _ name: String, _ f: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 0) {
            Button { f(-1) } label: { Image(systemName: "minus").font(.footnote.weight(.bold)).frame(width: 34, height: 44) }.accessibilityLabel("Less \(name)")
            VStack(spacing: -2) { Text(v).font(.headline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6); Text(u).font(.caption2).foregroundStyle(Ink.sub) }.frame(maxWidth: .infinity)
            Button { f(1) } label: { Image(systemName: "plus").font(.footnote.weight(.bold)).frame(width: 34, height: 44) }.accessibilityLabel("More \(name)")
        }.buttonRepeatBehavior(.enabled).foregroundStyle(Ink.main).background(Ink.track, in: .rect(cornerRadius: 14, style: .continuous))
    }
}
struct ChooseExerciseView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    let pick: (String) -> Void
    @State private var find = ""
    @State private var muscle = Muscle.legs
    var body: some View {
        let all = m.records.allExercises.filter { find.isEmpty || $0.name.localizedCaseInsensitiveContains(find) }
        NavigationStack {
            List {
                if !find.isEmpty, !all.contains(where: { $0.name.lowercased() == find.lowercased() }) { Section { Picker("Part of the body", selection: $muscle) { ForEach(Muscle.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) } }; Button("Add “\(find)”") { let e = Exercise(UUID().uuidString, find, muscle, custom: true); m.change { $0.exercises.append(e) }; pick(e.id); dismiss() } } }
                ForEach(Muscle.allCases, id: \.self) { g in let l = all.filter { $0.muscle == g }; if !l.isEmpty { Section(g.rawValue.capitalized) { ForEach(l) { e in Button(e.name) { pick(e.id); dismiss() }.foregroundStyle(Ink.main) } } } }
            }.searchable(text: $find, prompt: "Find or add an exercise").navigationTitle("Exercises").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

// MARK: Fitness

struct FitnessView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, f = a.data.series(.fitness, t - 400, t), r = a.ask("Is my fitness changing?")
        SubjectPage(tone: .training, title: "Fitness") {
            HeroTitle(r.title); HeroText(f.count >= 4 ? "How much oxygen your body can use when you work hard. " + (r.lines.first ?? "") : (r.lines.first ?? ""))
            if f.count >= 4 { FitnessClimb(points: monthly(f), words: w).padding(.top, 18); HeroNote("Each bar is the average of one month. Your watch estimates this from walks, runs and hikes outside.") }
        } cards: {
            let h = a.data.series(.heartRecovery, t - 200, t).map(\.value)
            if h.count >= 4 { let l = Stats.mean(Array(h.suffix(4))); Card(tone: .heart, icon: "arrow.down.heart.fill", label: "After you stop", title: "Your heart slows by \(w.number(l)) beats in the first minute", note: "The faster it drops, the fitter your heart usually is.") { DropPicture(drop: l) } }
            let runs = a.data.workouts.filter { $0.activity == .run && ($0.km ?? 0) > 2 && $0.averageHeart != nil }
            if runs.count >= 8 { let b = runs.map { ($0, $0.averageHeart! * $0.minutes / $0.km!) }, k = max(3, b.count / 4), o = Stats.mean(b.prefix(k).map(\.1)), n = Stats.mean(b.suffix(k).map(\.1)); Card(tone: .training, icon: "figure.run", label: "Same run, less effort", title: abs(n - o) / o < 0.015 ? "Running takes about the same effort" : n < o ? "Running takes your heart less work than before" : "Running takes your heart a bit more work now", note: "Heartbeats for each \(w.distanceUnit): \(w.number(o * w.unitKm)) before, \(w.number(n * w.unitKm)) now.") { Spark(values: b.suffix(30).map { -$0.1 }, tone: .training).frame(height: 60) } }
            Card(tone: .training, icon: "info.circle.fill", label: "What helps", title: "Mostly easy, sometimes hard", note: "Regular easy movement and a few harder minutes each week raise fitness for most people. It takes months, not days.") { EmptyView() }
        }
    }
    private func monthly(_ f: [(day: Day, value: Double)]) -> [(Day, Double)] { Dictionary(grouping: f) { $0.day.monthStart }.map { ($0.key, Stats.mean($0.value.map(\.value))) }.sorted { $0.0 < $1.0 }.suffix(12).map { $0 } }
}
/// Months as steps of a stair.
struct FitnessClimb: View {
    let points: [(Day, Double)], words: Words
    var body: some View {
        let v = points.map(\.1), lo = (v.min() ?? 0) - max(0.8, ((v.max() ?? 1) - (v.min() ?? 0)) * 0.5), hi = v.max() ?? 1
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(points.enumerated()), id: \.offset) { i, p in VStack(spacing: 5) {
                if i == 0 || i == points.count - 1 { Text(words.number(p.1, 1)).font(.footnote.weight(.bold)).fixedSize() }
                UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 8).fill(LinearGradient(colors: i == points.count - 1 ? [.white, Color(hex: 0xCFF7DC)] : [Color(hex: 0x62DB90), Color(hex: 0x35BE6D).opacity(0.6)], startPoint: .top, endPoint: .bottom)).frame(height: max(14, 150 * CGFloat((p.1 - lo) / max(0.001, hi - lo))))
                Text(Words.months[p.0.month - 1].prefix(1)).font(.caption.weight(.medium)).opacity(0.86)
            }.frame(maxWidth: .infinity) }
        }.frame(height: 205, alignment: .bottom).accessibilityElement(children: .ignore).accessibilityLabel("Fitness from \(words.number(v.first ?? 0, 1)) to \(words.number(v.last ?? 0, 1)) over \(points.count) months")
    }
}
struct DropPicture: View { let drop: Double
    var body: some View { Chart { ForEach(0..<31, id: \.self) { i in let x = Double(i) * 2, y = -drop * (1 - exp(-x / 26)) / (1 - exp(-60 / 26.0)); AreaMark(x: .value("", x), yStart: .value("", -drop * 1.25), yEnd: .value("", y)).foregroundStyle(LinearGradient(colors: [Tone.heart.mark.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom)); LineMark(x: .value("", x), y: .value("", y)).lineStyle(.init(lineWidth: 3.5, lineCap: .round)).foregroundStyle(Tone.heart.mark) } }.chartYAxis(.hidden).chartXAxis { AxisMarks(values: [0, 30, 60]) { v in AxisValueLabel(anchor: v.index == 0 ? .topLeading : v.index == 2 ? .topTrailing : .top) { Text(["You stop", "30 seconds", "1 minute"][v.index]).font(.caption.weight(.medium)).foregroundStyle(Ink.axis).fixedSize() } } }.frame(height: 110).drawnText().accessibilityHidden(true) } }
