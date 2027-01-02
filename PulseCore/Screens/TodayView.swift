import SwiftUI
import PulseEngine

struct TodayView: View {
    @Environment(\.dynamicTypeSize) private var size
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, t = a.today, have = m.have, reading = if case .reading = m.importing { true } else { false }
        PageScroll {
            VStack(spacing: 14) {
                Tip(id: "today", text: have == .ready ? "This is your day at a glance: how rested you are, last night and your energy. Tap anything to see more." : have == .nothing || have == .phone ? "This is where your day shows up. Start with anything below. It gets more useful with every day you add." : "This is your day at a glance. It fills in as your watch records more. Tap anything to see more.")
                if case .reading(let p, let s) = m.importing { ImportCard(share: p, text: s) }
                switch have {
                case .nothing: if !reading { NoHealthCard() }
                case .phone, .newWatch: if a.records.onBreak(t) != nil || m.expecting { MorningHero(state: a.recovery(t)) } else { StepsHero() }
                case .ready, .nights: if m.isEvening { EveningHero() } else { MorningHero(state: a.recovery(t)) }
                }
                if have == .newWatch { WatchTonightCard() }
                if m.records.follows(.journal) { FeelCard() }
                if [.nothing, .phone, .newWatch].contains(have) { StartHere() }
                if have != .nothing {
                    if let u = a.unusual(t) { UnusualCard(u: u) }
                    (size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))) {
                        if m.records.follows(.sleep), let n = a.sleep[t] {
                            Tile(tone: .sleep, icon: "moon.stars.fill", label: "Sleep", value: a.words.hm(n.asleep), to: .sleep(t)) { VStack(spacing: 6) { MiniNight(night: n.main).frame(height: 46); HStack { Text(a.words.time(n.main.start)); Spacer(); Text(a.words.time(n.main.end)) }.font(.caption2.weight(.medium)).opacity(0.84) } }
                        }
                        if m.records.follows(.heart), let r = a.data.latest(.restingHeart, upTo: t), t - r.day <= 1 {
                            let z = a.data.series(.restingHeart, t - 13, t), x = z.map(\.value), back = z.first.map { t - $0.day } ?? 0, u = a.baseline.usual(.restingHeart, before: t)
                            Tile(tone: .heart, icon: "heart.fill", label: "Resting heart", value: a.words.number(r.value), unit: "bpm", to: .heart(t)) { if x.count > 1 { VStack(spacing: 6) { MiniBand(values: x, low: u?.low ?? r.value - 2, high: u?.high ?? r.value + 2).frame(height: 46); HStack { Text(back >= 12 ? "2 weeks ago" : back == 1 ? "Yesterday" : "\(back) days ago"); Spacer(); Text("Today").fontWeight(.semibold) }.font(.caption2.weight(.medium)).opacity(0.84) } } else { Text("Your first reading").font(.footnote.weight(.medium)).opacity(0.88) } }
                        }
                    }.fixedSize(horizontal: false, vertical: true)
                    if m.isEvening { BedtimeCard() }
                    if m.records.follows(.energy), let e = a.energy(t) { Card(tone: .energy, icon: "bolt.fill", label: "Energy, an estimate", title: a.words.energyTitle(e), to: .energy(t)) { EnergyCurve(day: e, words: a.words, small: true) } }
                }
                if a.records.onBreak(t) == nil, let x = m.runningTrial(), let p = x.planned(t) { TrialTodayCard(trial: x, doIt: p) }
                if have == .ready, !m.expecting, a.records.onBreak(t) == nil {
                    let c = a.lookBack(.month)
                    if !c.isEmpty { NavigationLink(value: Route.lookBack) { Row(icon: "calendar", tint: Tone.look.text, title: "Look back", detail: a.lookBackTitle(c, .month)) }.buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 8).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityIdentifier("lookBack") }
                }
                if have == .phone { WithWatchCard() }
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .refreshable { await m.readHealth() }
        .background { Ink.page.overlay(alignment: .top) { LinearGradient(colors: [(have == .phone || have == .newWatch ? Tone.movement : m.isEvening ? .sleep : .recovery).mark.opacity(0.24), .clear], startPoint: .top, endPoint: .bottom).frame(height: 520) }.ignoresSafeArea() }
        .navigationTitle(a.words.weekday(t) + ", " + a.words.date(t))
        .toolbarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { m.sheet = .you } label: { Image(systemName: "person.fill").foregroundStyle(Ink.main) }.tint(Ink.main).accessibilityLabel("You and settings").accessibilityIdentifier("you") } }
    }
}

/// Said once at the top of a tab, then never again.
struct Tip: View {
    @Environment(AppModel.self) private var m
    let id: String, text: String
    var body: some View {
        if m.tip(id) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "hand.wave.fill").font(.body.weight(.semibold)).foregroundStyle(Tone.energy.mark).padding(.top, 1).accessibilityHidden(true)
                Text(text).font(.subheadline.weight(.medium)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button { withAnimation(.snappy) { m.closeTip(id) } } label: { Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(Ink.sub).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).padding(.top, -12).padding(.trailing, -12).padding(.bottom, -12).accessibilityLabel("Got it, hide this").accessibilityIdentifier("tip-\(id)")
            }.padding(16).background(Ink.card, in: .rect(cornerRadius: 22, style: .continuous))
        }
    }
}

/// The top of Today for someone whose watch, or lack of one, leaves steps as the best answer.
struct StepsHero: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, now = a.data[.steps, t] ?? 0, past = a.data.series(.steps, t - 7, t - 1).map(\.value), u = Usual(a.data.series(.steps, t - 60, t - 1).map(\.value), floor: 500), mean = past.isEmpty ? nil : Stats.mean(past)
        NavigationLink(value: Route.movement) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) { Image(systemName: "figure.walk").font(.footnote.weight(.semibold)); Text("Movement").font(.subheadline.weight(.semibold)); Spacer(); Image(systemName: "chevron.right").font(.caption.weight(.bold)).opacity(0.75) }
                HeroNumber(value: w.number(now), unit: "steps so far today").padding(.top, 6)
                HeroText(mean.map { v in "Your last week: about \(w.number((v / 100).rounded() * 100)) a day" + (u.map { v > $0.high ? ", more than usual for you." : v < $0.low ? ", fewer than usual for you." : ", as usual for you." } ?? ".") } ?? "Carry your iPhone and this fills in by itself.")
                if past.count >= 2 { DayBars(bars: days(t - 6, t).map { .init(day: $0, value: a.data[.steps, $0]) }, tone: .movement, words: w, low: u?.low, high: u?.high, onField: true, today: t) { $0 >= 1000 ? w.number($0 / 1000, 1) + "k" : w.number($0) }.padding(.top, 14) }
            }.foregroundStyle(.white).padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tone.movement.field, in: .rect(cornerRadius: 30, style: .continuous)).multilineTextAlignment(.leading)
        }.buttonStyle(CardPress())
    }
}
/// A new watch: what happens tonight, and what it leads to.
struct WatchTonightCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 5) { Image(systemName: "moon.stars.fill").font(.footnote.weight(.semibold)); Text("Tonight").font(.subheadline.weight(.semibold)) }
            Text("Wear your watch to bed").font(.title3.weight(.bold))
            Text("Tomorrow morning you’ll see how you slept. After \(Usual.need) nights you’ll also see Recovery: how rested you are, next to what is usual for you.").font(.subheadline).opacity(0.88)
            HStack(spacing: 5) { ForEach(0..<Usual.need, id: \.self) { i in Capsule().fill(.white.opacity(i == 0 ? 0.95 : 0.25)).frame(height: 8) } }.accessibilityHidden(true)
        }.fixedSize(horizontal: false, vertical: true).foregroundStyle(.white).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Tone.sleep.field, in: .rect(cornerRadius: 26, style: .continuous))
    }
}
/// Things that work without a watch and without Apple Health. Gone once most of them were tried.
struct StartHere: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let r = m.records, did = [!m.a.data.workouts.isEmpty, r.checkIns.values.contains { !$0.habits.isEmpty }, !r.lifts.isEmpty, !r.labs.isEmpty]
        if did.filter({ $0 }).count < 3 {
            Group_(title: "Start here") {
                if r.follows(.journal) { row("square.and.pencil", .pattern, "Write down your day", "A minute a day shows what helps you", did[1], "start-journal") { m.sheet = .checkIn(m.today) } }
                if r.follows(.training) {
                    row("figure.run", .training, "Start a walk or a workout", "Your iPhone records it", did[0], "start-workout") { m.sheet = .start }
                    row("dumbbell.fill", .training, "Log your lifts", "See what gets stronger", did[2], "start-lift") { m.sheet = .lift(nil) }
                }
                row("testtube.2", .labs, "Add a lab report", "From a photo or a PDF", did[3], "start-labs") { m.change { $0.settings.follows.insert(.labs) }; m.sheet = .addLab }
            }
        }
    }
    private func row(_ s: String, _ t: Tone, _ n: String, _ d: String, _ done: Bool, _ id: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Row(icon: s, tint: t.text, title: n, detail: d) { if done { Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Tone.recovery.text).accessibilityLabel("Done") } else { Chevron() } } }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
}
struct WithWatchCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "applewatch").font(.title2.weight(.semibold)).foregroundStyle(Tone.sleep.text)
            VStack(alignment: .leading, spacing: 2) { Text("With an Apple Watch").font(.headline).foregroundStyle(Ink.main); Text("Sleep, heart, energy and recovery appear here by themselves. You don’t need one for the rest.").font(.subheadline).foregroundStyle(Ink.sub) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityElement(children: .combine)
    }
}

struct MorningHero: View {
    @Environment(AppModel.self) private var m
    let state: RecoveryState
    var body: some View {
        let a = m.a, w = a.words, ring = a.ring
        VStack(spacing: 12) {
            DayRing(marks: ring, nowMinute: a.calendar.minuteOfDay(a.now)).frame(width: 304, height: 304)
                .overlay { center.frame(width: 190) }
            VStack(spacing: 5) {
                Text("Your last 24 hours").font(.footnote.weight(.medium)).foregroundStyle(Ink.sub)
                Legend(items: [.init(Ink.asleep, "Asleep", a.sleep[a.today].map { w.hm($0.asleep) }), .init(Ink.move, "Moving", ring.contains { $0.kind == .moving } ? w.hm(Double(ring.filter { $0.kind == .moving }.count) * 10) : nil), .init(Ink.rest, "Resting")]).fixedSize()
            }
            VStack(spacing: 6) {
                Text(title).font(.title.weight(.bold)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                Text(text).font(.callout).foregroundStyle(Ink.sub).multilineTextAlignment(.center)
            }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4).padding(.top, 6)
            if state.value != nil {
                if m.explainRecovery {
                    NavigationLink(value: Route.recovery(a.today)) {
                        Row(icon: "leaf.fill", tint: Tone.recovery.text, title: "Recovery means how rested your body is", detail: m.showNumbers ? "From 1 to 99. Higher is better. See what moved it." : "See what moved it.")
                    }.buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 8).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)).padding(.top, 6).accessibilityIdentifier("seeWhy").onAppear { m.meetRecovery() }
                } else {
                    NavigationLink(value: Route.recovery(a.today)) { HStack(spacing: 4) { Text("See why"); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }.font(.callout.weight(.semibold)).foregroundStyle(Tone.recovery.text).padding(.horizontal, 16).frame(minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel("See why your recovery is like this").accessibilityIdentifier("seeWhy")
                }
            }
            if case .onBreak = state { Button("I’m back") { m.change { r in if let i = r.breaks.lastIndex(where: { $0.covers(a.today) }) { r.breaks[i].to = a.today - 1 } } }.buttonStyle(QuietButton()).frame(width: 180) }
        }.padding(.top, 2).padding(.bottom, state.value == nil ? 8 : 0)
    }
    @ViewBuilder private var center: some View {
        let w = m.a.words
        switch state {
        case .ready(let r):
            VStack(spacing: 0) {
                Text("Recovery").font(.system(size: 15, weight: .semibold)).foregroundStyle(Tone.recovery.text)
                if m.showNumbers { Text("\(r.score)").font(.system(size: 72, weight: .bold)).tracking(-3); if let l = r.usualLow, let h = r.usualHigh { Text("Usual \(l) to \(h)").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.sub) } }
                else { Text(w.recoveryShort(r)).font(.system(size: 32, weight: .bold)).tracking(-0.5).multilineTextAlignment(.center).frame(width: 128).padding(.top, 2) }
            }.accessibilityElement(children: .combine)
        case .learning(let n, let k): VStack(spacing: 2) { Text("Nights so far").font(.system(size: 15, weight: .semibold)).foregroundStyle(Tone.recovery.text); Text("\(n)").font(.system(size: 64, weight: .bold)); Text("of \(k)").font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.sub) }.accessibilityElement(children: .combine)
        case .onBreak: Image(systemName: "leaf.fill").font(.system(size: 52)).foregroundStyle(Tone.recovery.mark.gradient)
        case .notSuited: Image(systemName: "heart.fill").font(.system(size: 52)).foregroundStyle(Tone.pregnancy.mark.gradient)
        case .noNight: Image(systemName: "moon.zzz.fill").font(.system(size: 50)).foregroundStyle(Ink.axis)
        }
    }
    private var title: String {
        let w = m.a.words
        switch state { case .ready(let r): return w.recoveryTitle(r); case .learning: return "Getting to know you"; case .onBreak: return "You’re on a break"; case .notSuited: return "One day at a time"; case .noNight: return "No sleep from last night" }
    }
    private var text: String {
        let w = m.a.words
        switch state {
        case .ready(let r): return w.recoveryWhy(r) + " " + w.recoveryAdvice(r)
        case .learning(let n, let k): return "Recovery shows how rested your body is. It needs \(k) nights with your watch on. \(k - n == 1 ? "One more" : "\(k - n) more") to go. Everything else already works."
        case .onBreak(let b): return (b.to.map { "Until \(w.date($0)). " } ?? "") + "No scores, goals or reminders. These days won’t count toward your usual."
        case .notSuited: return "Your heart rate and temperature change on purpose now, so there is no recovery score. Sleep and heart are still here."
        case .noNight: return "Recovery comes from what your watch sees while you sleep. Wear it tonight and it will be here in the morning."
        }
    }
}
struct EveningHero: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, t = a.today, w = a.words, active = a.activeMinutes(t), steps = a.data[.steps, t] ?? 0, ring = a.ring, u = Usual(a.data.series(.steps, t - 60, t - 1).map(\.value), floor: 500)
        VStack(spacing: 12) {
            DayRing(marks: ring, nowMinute: a.calendar.minuteOfDay(a.now)).frame(width: 304, height: 304).overlay {
                VStack(spacing: 0) { Text("Active today").font(.system(size: 15, weight: .semibold)).foregroundStyle(Tone.sleep.text); Text(w.hm(active)).font(.system(size: 38, weight: .bold)).tracking(-1.2).lineLimit(1).minimumScaleFactor(0.6).frame(width: 124); Text("\(w.number((steps / 100).rounded() * 100)) steps").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.sub) }.accessibilityElement(children: .combine)
            }
            Legend(items: [.init(Ink.asleep, "Asleep"), .init(Ink.move, "Moving"), .init(Ink.rest, "Resting")]).fixedSize()
            VStack(spacing: 6) {
                Text(active >= 20 ? "You moved well today" : "A quieter day").font(.title.weight(.bold)).accessibilityAddTraits(.isHeader)
                Text(u.map { steps < $0.low ? "Fewer steps than usual. That’s fine now and then." : steps > $0.high ? "More steps than usual for you." : "About as many steps as usual for you." } ?? "The day is nearly done.").font(.callout).foregroundStyle(Ink.sub)
            }.multilineTextAlignment(.center).padding(.top, 6)
        }.padding(.bottom, 8)
    }
}

struct FeelCard: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let c = m.checkIn(m.today)
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack { Text("How do you feel?").font(.headline).fixedSize(); Spacer(minLength: 8); faces(c, wide: false) }
                VStack(alignment: .leading, spacing: 10) { Text("How do you feel?").font(.headline); faces(c, wide: true) }
            }
            if c.feeling != nil || m.isEvening {
                Button { m.sheet = .checkIn(m.today) } label: { Row(icon: "square.and.pencil", tint: Tone.pattern.text, title: c.habits.isEmpty ? "Add a little more about today" : "Change today’s check-in") }.buttonStyle(.plain).accessibilityIdentifier("moreCheckIn")
            }
        }.padding(.vertical, 8).padding(.leading, 18).padding(.trailing, 10).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
    }
    private func faces(_ c: CheckIn, wide: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach([(Feeling.rough, "Rough", "cloud.rain.fill"), (.okay, "Okay", "cloud.sun.fill"), (.good, "Good", "sun.max.fill")], id: \.1) { f, l, s in
                Button { m.feel(f) } label: {
                    VStack(spacing: 2) { Image(systemName: s).font(.system(size: 19, weight: .semibold)); Text(l).font(.caption2.weight(.semibold)).lineLimit(1) }
                        .foregroundStyle(c.feeling == f ? .white : Ink.main).frame(minWidth: 58, maxWidth: wide ? .infinity : nil, minHeight: 52).background(c.feeling == f ? AnyShapeStyle(Tone.pattern.field) : AnyShapeStyle(Ink.track), in: .rect(cornerRadius: 18, style: .continuous))
                }.buttonStyle(.plain).accessibilityLabel("I feel \(l.lowercased())").accessibilityAddTraits(c.feeling == f ? .isSelected : [])
            }
        }
    }
}

struct UnusualCard: View {
    @Environment(AppModel.self) private var m
    let u: Unusual
    var body: some View {
        NavigationLink(value: Route.unusual(u.day)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 5) { Image(systemName: "exclamationmark.bubble.fill"); Text("Something’s different"); Spacer(); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }.font(.subheadline.weight(.semibold))
                Text(m.a.words.unusualTitle(u)).font(.title3.weight(.semibold))
                ForEach(u.signs) { s in HStack { Text(m.a.words.signName(s.sign)); Spacer(); Image(systemName: s.distance > 0 ? "arrow.up" : "arrow.down").font(.footnote.weight(.bold)); Text(m.a.words.signValue(s)).fontWeight(.semibold) }.font(.subheadline) }
            }.foregroundStyle(.white).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Tone.menopause.field, in: .rect(cornerRadius: 26, style: .continuous))
        }.buttonStyle(CardPress()).accessibilityIdentifier("unusualCard")
    }
}

struct TrialTodayCard: View {
    @Environment(AppModel.self) private var m
    let trial: Trial, doIt: Bool
    var body: some View {
        let t = m.today
        Card(tone: .pattern, icon: "flask.fill", label: "You’re trying this, day \(t - trial.start + 1) of \(trial.plan.count)", title: doIt ? "Today: \(trial.habitName.lowercasedFirst)" : "Not today: \(trial.habitName.lowercasedFirst)", to: .trial(trial.id), touchable: true) {
            HStack(spacing: 10) {
                ForEach([(true, "I did"), (false, "I didn’t")], id: \.0) { v, l in
                    Button { m.change { r in if let i = r.trials.firstIndex(where: { $0.id == trial.id }) { r.trials[i].did[t] = r.trials[i].did[t] == v ? nil : v } } } label: { let on = trial.did[t] == v; Label(l, systemImage: on ? "checkmark.circle.fill" : "circle").font(.subheadline.weight(.semibold)).foregroundStyle(on ? .white : Ink.main).frame(maxWidth: .infinity, minHeight: 46).background(on ? Tone.pattern.text : Ink.track, in: .rect(cornerRadius: 14)) }.buttonStyle(.plain).accessibilityAddTraits(trial.did[t] == v ? .isSelected : [])
                }
            }
        }
    }
}
extension String { var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() } }

struct BedtimeCard: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        if m.records.follows(.sleep), let b = Reminder.bedtime(m) {
            Card(tone: .sleep, icon: "bed.double.fill", label: "Tonight", title: "Lights out around \(m.a.words.clock((Double(b) / 5).rounded() * 5))", note: "Leaves time to fall asleep and get \(m.a.words.hm(m.a.need.minutes)) of sleep by \(m.a.words.clock(Double(m.wakeAt))).", to: .tonight) { EmptyView() }
        }
    }
}

struct ImportCard: View {
    let share: Double, text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reading your history").font(.title3.weight(.semibold))
            ProgressView(value: share).tint(Tone.recovery.mark)
            Text(text + ". The first time can take a few minutes. You can keep using your iPhone.").font(.subheadline).foregroundStyle(Ink.sub)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
    }
}

/// Nothing came in from Health. Apple doesn't tell apps why, so both reasons are explained.
struct NoHealthCard: View {
    @Environment(AppModel.self) private var m
    @Environment(\.openURL) private var open
    @State private var canAsk = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "heart.text.square.fill").font(.largeTitle).foregroundStyle(Tone.heart.mark)
            Text("Apple Health isn’t shared yet").font(.title2.weight(.bold))
            Text("Share it to see your sleep, heart and steps here. If you already did, the Health app may still be empty.").foregroundStyle(Ink.sub)
            if canAsk { Button("Connect Apple Health") { Task { await m.askHealth(m.records.settings.follows); canAsk = false; await m.readAgain() } }.buttonStyle(MainButton()) }
            else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("How to turn it on").font(.headline)
                    Text("1. Open the Health app and tap your picture.\n2. Tap Apps, then PulseCore.\n3. Turn on what you want to share.").font(.subheadline).foregroundStyle(Ink.sub).lineSpacing(3)
                }
                Button("Open Health") { if let u = URL(string: "x-apple-health://") { open(u) } }.buttonStyle(MainButton())
                Button("Look again") { Task { await m.readAgain() } }.buttonStyle(QuietButton())
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
        .task { canAsk = await m.canAskHealth() }
    }
}

// MARK: Why this recovery

/// One page for last night: the answer, what moved it, every measurement, and how each one changed over a month.
struct RecoveryView: View {
    @Environment(AppModel.self) private var m
    let day: Day
    @State private var pick: String?
    /// One measurement of last night next to what is usual.
    private struct Item: Identifiable { var id: String, name: String, short: String, text: String, low: Double, high: Double, value: Double, effect: String, metric: Metric?, note: String }
    var body: some View {
        let a = m.a, w = a.words, r = a.recovery(day).value, list = items(r)
        SubjectPage(tone: .recovery, title: "Recovery") {
            if let r {
                if m.showNumbers { HeroNumber(value: "\(r.score)", unit: r.usualLow.map { "usual \($0) to \(r.usualHigh ?? 99)" }) } else { HeroTitle(w.recoveryTitle(r)) }
                HeroText(m.showNumbers ? w.recoveryTitle(r) + ". " + w.recoveryWhy(r) : w.recoveryWhy(r))
                Text("What raised or lowered it").font(.headline).padding(.top, 22).padding(.bottom, 12)
                PushBars(parts: r.parts, words: w)
                HeroNote("Recovery is our estimate of how rested your body is, next to your last 60 days. How you feel counts more.")
            } else { HeroTitle("No recovery for this day"); HeroText("Recovery is how rested your body is. It needs a night with your watch on.").padding(.bottom, 12) }
        } cards: {
            if !list.isEmpty {
                Card(tone: .recovery, icon: "list.bullet", label: "Last night, part by part", title: Self.sum(list), note: (r?.missing).flatMap { $0.isEmpty ? nil : "Not recorded: " + $0.map { w.partName($0).lowercased() }.joined(separator: ", ") + "." }) {
                    VStack(spacing: 16) { ForEach(list) { p in VStack(spacing: 6) {
                        HStack { Text(p.name).font(.subheadline.weight(.medium)); Spacer(); Text(p.text).font(.subheadline.weight(.semibold)) }.foregroundStyle(Ink.main)
                        RangeBar(low: p.low, high: p.high, value: p.value, tone: .recovery)
                    }.accessibilityElement(children: .combine).accessibilityValue(p.effect) } }
                    Legend(items: [.init(Tone.recovery.soft, "Your usual range"), .init(Color(0x1B3FC0, 0xFFFFFF), "Last night")])
                }
            }
            month(r, list, a, w)
            if let r { Card(tone: .recovery, icon: "checkmark.shield.fill", label: "How sure is this?", title: r.sure == .very ? "Based on plenty of your own nights" : "Some parts are missing", note: "One night outside your usual is common. A few in a row say more. This isn’t a medical check.", to: .how) { SureBar(sure: r.sure, tone: .recovery) } }
        }
        .onDisappear { if r != nil, m.tip("recovery") { m.closeTip("recovery") } }
    }
    private static func sum(_ l: [Item]) -> String {
        let out = l.filter { $0.value < $0.low || $0.value > $0.high }
        guard let f = out.first else { return "Everything was in your usual range" }
        if out.count > 1 { return "\(["", "", "Two", "Three", "Four", "Five", "Six"][min(6, out.count)]) things were different from usual" }
        return f.id == "load" ? "You trained \(f.value > f.high ? "more" : "less") than usual lately" : "\(f.name) was \(f.value > f.high ? "higher" : "lower") than usual"
    }
    /// The last 30 days of recovery or of any one measurement.
    @ViewBuilder private func month(_ r: Recovery?, _ list: [Item], _ a: Analysis, _ w: Words) -> some View {
        let h = days(day - 29, day).compactMap { d in a.recoveryHistory[d].map { LongLine.P(day: d, value: $0) } }, score = m.showNumbers && h.count >= 7 && r != nil, more = list.filter { $0.metric != nil }, now = more.first { $0.id == pick } ?? (score ? nil : more.first)
        if score || now != nil {
            Card(tone: .recovery, icon: "calendar", label: "Last 30 days", title: now?.name ?? trend(h.map(\.value)), note: now?.note ?? "The shaded part is your usual range.", touchable: true) {
                FlowLayout(spacing: 6, line: 6) {
                    if score { Button { pick = "score" } label: { Pill(text: "Recovery", on: now == nil, tone: .recovery) }.buttonStyle(.plain).accessibilityAddTraits(now == nil ? .isSelected : []) }
                    ForEach(more) { k in Button { pick = k.id } label: { Pill(text: k.short, on: now?.id == k.id, tone: .recovery) }.buttonStyle(.plain).accessibilityAddTraits(now?.id == k.id ? .isSelected : []) }
                }
                if let n = now, let k = n.metric {
                    let temp = k == .wristTemp, vary = k == .variation || k == .variationRMSSD, base = temp ? (n.low + n.high) / 2 : 0
                    LongLine(points: a.data.series(k, day - 29, day).map { .init(day: $0.day, value: $0.value - base) }, tone: .recovery, words: w, band: (n.low - base, n.high - base), show: { v in temp ? w.warmer(v) : vary ? w.place(v, n.low, n.high) : k == .oxygen ? w.number(v) + "%" : w.number(v, k == .breathing ? 1 : 0) }, axis: { v in temp ? w.warmer(v) : vary ? "" : k == .oxygen ? w.number(v) + "%" : w.number(v, k == .breathing ? 1 : 0) }, height: 190, pickText: { w.date($0) })
                } else { LongLine(points: h, tone: .recovery, words: w, band: r?.usualLow.map { (Double($0), Double(r?.usualHigh ?? 99)) }, show: { w.number($0) }, axis: { w.number($0) }, height: 190, pickText: { w.date($0) }) }
            }
        }
    }
    private func items(_ r: Recovery?) -> [Item] {
        let a = m.a, w = a.words, d = a.data, signs = a.signs(day)
        func note(_ k: Metric) -> String { switch k { case .variation, .variationRMSSD: "The gaps between heartbeats change a little all the time. When you’re rested they usually change more, so higher is better."; case .breathing: "Breaths a minute while asleep. For most people it hardly changes."; case .wristTemp: "How far your wrist was from its usual warmth. A warm room or a late meal can raise it."; case .oxygen: "Oxygen in your blood while asleep. A loose watch can read too low."; default: "Beats a minute. It often goes up after alcohol, a short night, or before a cold." } }
        var o: [Item] = (r?.parts ?? []).map { p in
            let k: Metric? = switch p.kind { case .variation: d[.variationRMSSD, day] != nil ? .variationRMSSD : .variation; case .heart: d[.sleepingHeart, day] != nil ? .sleepingHeart : .restingHeart; case .breathing: .breathing; case .temperature: .wristTemp; case .sleep, .load: nil }
            return .init(id: p.id, name: w.partName(p.kind), short: ["heart": "Heart", "variation": "Heartbeat", "breathing": "Breathing", "temperature": "Temperature"][p.id] ?? "", text: w.partValue(p), low: p.low, high: p.high, value: p.value, effect: w.partEffect(p), metric: k, note: k.map(note) ?? "")
        }
        // Oxygen never counts toward recovery. Without a recovery, all measurements still show.
        for s in signs where s.sign == .oxygen || r == nil { o.append(.init(id: s.sign.rawValue, name: w.signName(s.sign), short: ["restingHeart": "Heart", "variation": "Heartbeat", "breathing": "Breathing", "wristTemp": "Temperature"][s.sign.rawValue] ?? "Oxygen", text: w.signValue(s), low: s.usual.low, high: s.usual.high, value: s.value, effect: s.inside ? "Usual" : s.distance > 0 ? "Higher than usual" : "Lower than usual", metric: s.sign.metric, note: note(s.sign.metric))) }
        return o
    }
    private func trend(_ v: [Double]) -> String { let k = v.count / 2, d = Stats.mean(Array(v.suffix(k))) - Stats.mean(Array(v.prefix(k))); return abs(d) < 3 ? "Steady over the month" : d > 0 ? "Better in the last two weeks" : "A little lower in the last two weeks" }
}
/// Points each part added (right) or took away (left).
struct PushBars: View {
    let parts: [RecoveryPart], words: Words
    var body: some View {
        let top = max(6, parts.map { abs($0.points) }.max() ?? 6)
        VStack(spacing: 10) {
            ForEach(parts.sorted { $0.points > $1.points }) { p in
                HStack(spacing: 10) {
                    Text(words.partName(p.kind)).font(.subheadline.weight(.medium)).frame(width: 136, alignment: .leading).drawnText().lineLimit(2).minimumScaleFactor(0.8)
                    GeometryReader { g in
                        let mid = g.size.width / 2, w = max(4, mid * CGFloat(abs(p.points) / top))
                        ZStack(alignment: .leading) {
                            Rectangle().fill(.white.opacity(0.4)).frame(width: 1.5).offset(x: mid)
                            Capsule().fill(p.points >= 0 ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x5FE0A6), .white], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(Color(hex: 0xFFB45C))).frame(width: w, height: 20).offset(x: p.points >= 0 ? mid + 2 : mid - w - 1)
                        }.frame(maxHeight: .infinity)
                    }.frame(height: 24)
                }.accessibilityElement(children: .ignore).accessibilityLabel("\(words.partName(p.kind)): \(words.partEffect(p))")
            }
            HStack { Color.clear.frame(width: 136, height: 1); Text("Lowered it"); Spacer(); Text("Raised it") }.font(.caption.weight(.medium)).opacity(0.86)
        }
    }
}

// MARK: Something unusual

struct UnusualView: View {
    @Environment(AppModel.self) private var m
    let day: Day
    private let reasons = ["Short night", "Alcohol", "Hard workout", "Late meal", "Travel", "Hot room", "Feeling ill", "Stress", "New medicine"]
    var body: some View {
        let a = m.a, w = a.words
        SubjectPage(tone: .menopause, title: "Something’s different") {
            if let u = a.unusual(day) {
                HeroTitle(w.unusualTitle(u))
                HeroText(u.nights > 1 ? "This is night \(u.nights) in a row. Each bar shows how far it was from your usual." : "Each bar shows how far last night was from your usual.")
                VStack(spacing: 18) { ForEach(u.signs) { s in FarBar(reading: s, words: w) } }.padding(.top, 22)
                HeroNote("PulseCore can’t tell you why. It isn’t a medical check.")
            } else { HeroTitle("Nothing is different now"); HeroText("Everything your watch measured last night was in your usual range.") }
        } cards: {
            if a.unusual(day) != nil {
                let note = m.records.signNotes[day] ?? SignNote(reasons: [], note: "")
                Card(tone: .menopause, icon: "text.bubble.fill", label: "What was going on?", title: "Any of these last night or yesterday?", note: note.reasons.isEmpty ? "This helps you recognize it next time. You can leave it empty." : "Noted. You’ll see it on this day in your journal.") {
                    FlowLayout(spacing: 8, line: 8) { ForEach(reasons, id: \.self) { r in Button { m.change { var n = $0.signNotes[day] ?? SignNote(reasons: [], note: ""); if n.reasons.remove(r) == nil { n.reasons.insert(r) }; $0.signNotes[day] = n } } label: { Pill(text: r, on: note.reasons.contains(r), tone: .menopause) }.buttonStyle(.plain).accessibilityAddTraits(note.reasons.contains(r) ? .isSelected : []) } }
                }
                Card(tone: .menopause, icon: "leaf.fill", label: "If you like", title: "An easier day is a good answer", note: "Drink enough, move lightly, and go to bed on time. See if tomorrow looks different.") {
                    if note.reasons.contains("Feeling ill"), m.records.onBreak(m.today) == nil { Button("Take a break while I’m ill") { m.change { $0.breaks.append(.init(reason: .ill, from: m.today, to: m.today + 3)) }; m.say("On a break for 3 days"); m.go(.today) }.buttonStyle(QuietButton()) }
                }
                Card(tone: .heart, icon: "stethoscope", label: "When to call a doctor", title: "Go by how you feel, not by this", note: "Call a doctor if you feel ill and it isn’t getting better, or if this goes on for more than a week. For chest pain, trouble breathing or fainting, call emergency services now.") { EmptyView() }
            }
        }
    }
}
struct FarBar: View {
    let reading: SignReading, words: Words
    var body: some View {
        let d = min(5, max(-5, reading.distance))
        VStack(alignment: .leading, spacing: 7) {
            HStack { Text(words.signName(reading.sign)).font(.headline); Spacer(); Text(words.signLong(reading)).font(.headline) }
            GeometryReader { g in
                let x = { (v: Double) in g.size.width * CGFloat((v + 5.4) / 10.8) }
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.16)).frame(height: 14)
                    Capsule().fill(.white.opacity(0.45)).frame(width: x(1.28) - x(-1.28), height: 14).offset(x: x(-1.28))
                    Capsule().fill(Color(hex: 0xFFE07A)).frame(width: abs(x(d) - x(d > 0 ? 1.28 : -1.28)), height: 14).offset(x: min(x(d), x(d > 0 ? 1.28 : -1.28)))
                    Circle().fill(.white).frame(width: 22, height: 22).offset(x: x(d) - 11)
                }.frame(maxHeight: .infinity)
            }.frame(height: 24)
            if reading.sign != .variation { Text("Usually \(usual)").font(.subheadline).opacity(0.88) }
        }.accessibilityElement(children: .combine)
    }
    private var usual: String { let u = reading.usual; return switch reading.sign { case .wristTemp: "within \(words.warmer((u.high - u.low) / 2).dropFirst())"; case .breathing: "\(words.number(u.low, 1)) to \(words.number(u.high, 1))"; default: "\(words.number(u.low)) to \(words.number(u.high))" } }
}
