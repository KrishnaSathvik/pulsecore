import SwiftUI
import PulseEngine

struct TodayView: View {
    @Environment(\.dynamicTypeSize) private var size
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, t = a.today, state = a.recovery(t), nothing = m.data.isEmpty && !m.isExample
        PageScroll {
            VStack(spacing: 14) {
                if case .reading(let p, let s) = m.importing { ImportCard(share: p, text: s) }
                else if nothing { NoHealthCard() }
                if !nothing { if m.isEvening { EveningHero() } else { MorningHero(state: state) } }
                if m.records.follows(.journal) { FeelCard() }
                if !nothing {
                    if let u = a.unusual(t) { UnusualCard(u: u) }
                    if a.records.onBreak(t) == nil, let x = m.runningTrial(), let p = x.planned(t) { TrialTodayCard(trial: x, doIt: p) }
                    (size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))) {
                        if m.records.follows(.sleep), let n = a.sleep[t] {
                            Tile(tone: .sleep, icon: "moon.stars.fill", label: "Sleep", value: a.words.hm(n.asleep), to: .sleep(t)) { VStack(spacing: 6) { MiniNight(night: n.main).frame(height: 46); HStack { Text(a.words.time(n.main.start)); Spacer(); Text(a.words.time(n.main.end)) }.font(.caption2.weight(.medium)).opacity(0.84) } }
                        }
                        if m.records.follows(.heart), let r = a.data.latest(.restingHeart, upTo: t), t - r.day <= 1 {
                            let z = a.data.series(.restingHeart, t - 13, t), x = z.map(\.value), back = z.first.map { t - $0.day } ?? 0, u = a.baseline.usual(.restingHeart, before: t)
                            Tile(tone: .heart, icon: "heart.fill", label: "Resting heart", value: a.words.number(r.value), unit: "bpm", to: .heart(t)) { VStack(spacing: 6) { MiniBand(values: x, low: u?.low ?? r.value - 2, high: u?.high ?? r.value + 2).frame(height: 46); HStack { Text(back >= 12 ? "2 weeks ago" : back == 1 ? "Yesterday" : "\(back) days ago"); Spacer(); Text("Today").fontWeight(.semibold) }.font(.caption2.weight(.medium)).opacity(0.84) } }
                        }
                    }.fixedSize(horizontal: false, vertical: true)
                    if m.isEvening { BedtimeCard() }
                    if m.records.follows(.energy), let e = a.energy(t) { Card(tone: .energy, icon: "bolt.fill", label: "Energy, an estimate", title: a.words.energyTitle(e), to: .energy(t)) { EnergyCurve(day: e, words: a.words, small: true) } }
                    let s = a.signs(t)
                    if m.records.follows(.heart), !s.isEmpty, !m.expecting { Card(tone: .recovery, icon: "moon.fill", label: "Overnight signs", title: a.words.signsTitle(s), note: "Each bar is your own usual range for that sign.", to: .signs(t)) { SignBars(signs: s, words: a.words) } }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .refreshable { await m.readHealth() }
        .background { Ink.page.overlay(alignment: .top) { LinearGradient(colors: [(m.isEvening ? Tone.sleep : .recovery).mark.opacity(0.24), .clear], startPoint: .top, endPoint: .bottom).frame(height: 520) }.ignoresSafeArea() }
        .navigationTitle(a.words.weekday(t) + ", " + a.words.date(t))
        .toolbarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { m.sheet = .you } label: { Image(systemName: "person.fill").foregroundStyle(Ink.main) }.tint(Ink.main).accessibilityLabel("You").accessibilityIdentifier("you") } }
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
                Text("Your last 24 hours. Longer lines, faster heart.").font(.footnote.weight(.medium)).foregroundStyle(Ink.sub)
                Legend(items: [.init(Ink.asleep, "Asleep", a.sleep[a.today].map { w.hm($0.asleep) }), .init(Ink.move, "Moving", ring.contains { $0.kind == .moving } ? w.hm(Double(ring.filter { $0.kind == .moving }.count) * 10) : nil), .init(Ink.rest, "Resting")]).fixedSize()
            }
            VStack(spacing: 6) {
                Text(title).font(.title.weight(.bold)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                Text(text).font(.callout).foregroundStyle(Ink.sub).multilineTextAlignment(.center)
            }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4).padding(.top, 6)
            if state.value != nil { NavigationLink(value: Route.recovery(a.today)) { Label("See why", systemImage: "chevron.right").labelStyle(TrailingIcon()).font(.subheadline.weight(.semibold)).foregroundStyle(Tone.recovery.text).frame(minHeight: 34) }.accessibilityIdentifier("seeWhy") }
            if case .onBreak = state { Button("I’m back") { m.change { r in if let i = r.breaks.lastIndex(where: { $0.covers(a.today) }) { r.breaks[i].to = a.today - 1 } } }.buttonStyle(QuietButton()).frame(width: 180) }
        }.padding(.top, 2).padding(.bottom, 8)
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
        case .learning(let n, let k): return "PulseCore compares you with yourself, so it needs \(k) nights with your watch on. \(k - n == 1 ? "One more" : "\(k - n) more") to go. The rest already works."
        case .onBreak(let b): return (b.to.map { "Until \(w.date($0)). " } ?? "") + "No scores, goals or reminders. These days won’t count toward your usual."
        case .notSuited: return "Your heart rate and temperature change on purpose now, so there is no recovery score. Sleep and heart are still here."
        case .noNight: return "Recovery comes from what your watch sees while you sleep. Wear it tonight and it will be here in the morning."
        }
    }
}
struct TrailingIcon: LabelStyle { func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 4) { c.title; c.icon.font(.caption.weight(.bold)) } } }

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
                HStack(spacing: 5) { Image(systemName: "exclamationmark.bubble.fill"); Text("Different from your usual"); Spacer(); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }.font(.subheadline.weight(.semibold))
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
        Card(tone: .pattern, icon: "flask.fill", label: "Your test, day \(t - trial.start + 1) of \(trial.plan.count)", title: doIt ? "Today: \(trial.habitName.lowercasedFirst)" : "Today: not \(trial.habitName.lowercasedFirst)", to: .trial(trial.id), touchable: true) {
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
            Text(text + ". The first time can take a few minutes. You can keep using your phone.").font(.subheadline).foregroundStyle(Ink.sub)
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
            Image(systemName: "heart.slash.fill").font(.largeTitle).foregroundStyle(Tone.heart.mark)
            Text("Nothing came in from Apple Health").font(.title2.weight(.bold))
            Text("Either PulseCore isn’t allowed to read it, or there is nothing there yet. Your iPhone doesn’t tell apps which.").foregroundStyle(Ink.sub)
            if canAsk { Button("Choose what to share") { Task { try? await m.health.ask(m.records.settings.follows); canAsk = false; await m.readAgain() } }.buttonStyle(MainButton()) }
            else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("To check").font(.headline)
                    Text("1. Open the Health app and tap your picture.\n2. Tap Apps, then PulseCore.\n3. Turn on what you want to share.").font(.subheadline).foregroundStyle(Ink.sub).lineSpacing(3)
                }
                Button("Open Health") { if let u = URL(string: "x-apple-health://") { open(u) } }.buttonStyle(MainButton())
                Button("Look again") { Task { await m.readAgain() } }.buttonStyle(QuietButton())
            }
            Text("Your journal, strength log and lab results work without it.").font(.subheadline).foregroundStyle(Ink.sub)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
        .task { if HealthReader.available { canAsk = await m.health.shouldAsk(m.records.settings.follows) } }
    }
}

// MARK: Why this recovery

struct RecoveryView: View {
    @Environment(AppModel.self) private var m
    let day: Day
    var body: some View {
        let a = m.a, w = a.words
        SubjectPage(tone: .recovery, title: "Recovery") {
            if let r = a.recovery(day).value {
                if m.showNumbers { HeroNumber(value: "\(r.score)", unit: r.usualLow.map { "usual \($0) to \(r.usualHigh ?? 99)" }) } else { HeroTitle(w.recoveryTitle(r)) }
                HeroText(m.showNumbers ? w.recoveryTitle(r) + ". " + w.recoveryWhy(r) : w.recoveryWhy(r))
                Text("What pushed it up or down").font(.headline).padding(.top, 22).padding(.bottom, 12)
                PushBars(parts: r.parts, words: w)
                HeroNote("PulseCore’s own estimate, next to your last 60 days. How you feel counts more.")
            } else { HeroTitle("No recovery for this day"); HeroText("It needs a night with your watch on.") }
        } cards: {
            if let r = a.recovery(day).value {
                Card(tone: .recovery, icon: "list.bullet", label: "Last night, part by part", title: r.parts.contains { $0.points <= -1.5 } ? "What held you back, and what helped" : r.parts.contains { $0.points >= 1.5 && ($0.value < $0.low || $0.value > $0.high) } ? "What helped you recover" : "Everything was close to usual") {
                    VStack(spacing: 16) { ForEach(r.parts) { p in VStack(spacing: 6) {
                        HStack { Text(w.partName(p.kind)).font(.subheadline.weight(.medium)); Spacer(); Text(w.partValue(p)).font(.subheadline.weight(.semibold)) }.foregroundStyle(Ink.main)
                        RangeBar(low: p.low, high: p.high, value: p.value, tone: .recovery)
                    }.accessibilityElement(children: .combine).accessibilityValue(w.partEffect(p)) } }
                    if !r.missing.isEmpty { Text("Not recorded: " + r.missing.map { w.partName($0).lowercased() }.joined(separator: ", ") + ".").font(.footnote).foregroundStyle(Ink.sub) }
                }
                let h = days(day - 29, day).compactMap { d in a.recoveryHistory[d].map { LongLine.P(day: d, value: $0) } }
                if h.count >= 7, m.showNumbers {
                    Card(tone: .recovery, icon: "chart.line.uptrend.xyaxis", label: "Last 30 days", title: trend(h.map(\.value)), note: "The shaded part is your usual range.", touchable: true) { LongLine(points: h, tone: .recovery, words: w, band: r.usualLow.map { (Double($0), Double(r.usualHigh ?? 99)) }, show: { w.number($0) }, axis: { w.number($0) }, height: 190, pickText: { w.date($0) }) }
                }
                Card(tone: .recovery, icon: "checkmark.shield.fill", label: "How sure is this?", title: r.sure == .very ? "Based on plenty of your own nights" : "Some parts are missing", note: "It weighs heartbeat variation most, then sleep and heart rate.", to: .how) { SureBar(sure: r.sure, tone: .recovery) }
            }
        }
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
            HStack { Color.clear.frame(width: 136, height: 1); Text("Held back"); Spacer(); Text("Helped") }.font(.caption.weight(.medium)).opacity(0.86)
        }
    }
}

// MARK: Overnight signs

struct SignsView: View {
    @Environment(AppModel.self) private var m
    let day: Day
    @State private var pick = Sign.restingHeart
    var body: some View {
        let a = m.a, w = a.words, s = a.signs(day)
        SubjectPage(tone: .recovery, title: "Overnight signs") {
            HeroTitle(s.isEmpty ? "Nothing was recorded overnight" : w.signsTitle(s))
            HeroText(s.isEmpty ? "Wear your watch to bed to see these." : "Five things your watch measures while you sleep, each next to your own last 60 nights.")
            VStack(spacing: 16) { ForEach(s) { x in VStack(spacing: 6) {
                HStack { Text(w.signName(x.sign)).font(.subheadline.weight(.medium)); Spacer(); Text(w.signLong(x)).font(.subheadline.weight(.semibold)) }
                FieldRange(position: x.usual.position(x.value), inside: x.inside)
            }.accessibilityElement(children: .combine) } }.padding(.top, 20)
            if !s.isEmpty { HeroNote("The light part of each bar is where most of your nights are.") }
        } cards: {
            let have = s.map(\.sign)
            if let now = s.first(where: { $0.sign == (have.contains(pick) ? pick : have.first) }) {
                Card(tone: .recovery, icon: "calendar", label: "Last 30 nights", title: w.signName(now.sign), note: about(now.sign), touchable: true) {
                    FlowLayout(spacing: 6, line: 6) { ForEach(have) { k in Button { pick = k } label: { Pill(text: short(k), on: now.sign == k, tone: .recovery) }.buttonStyle(.plain) } }
                    let base = now.sign == .wristTemp ? now.usual.middle : 0
                    LongLine(points: a.data.series(now.sign.metric, day - 29, day).map { .init(day: $0.day, value: $0.value - base) }, tone: .recovery, words: w, band: (now.usual.low - base, now.usual.high - base), show: { fmt(now.sign, $0) }, axis: { fmt(now.sign, $0) }, height: 190, pickText: { w.date($0) })
                }
            }
            Card(tone: .recovery, icon: "info.circle.fill", label: "Good to know", title: "One night outside is common", note: "About one night in five falls outside your usual range with nothing wrong. A few nights in a row say more. This isn’t a medical check.") { EmptyView() }
        }
    }
    private func short(_ s: Sign) -> String { switch s { case .restingHeart: "Heart"; case .variation: "Variation"; case .breathing: "Breathing"; case .wristTemp: "Temperature"; case .oxygen: "Oxygen" } }
    private func fmt(_ s: Sign, _ v: Double) -> String { let w = m.a.words; return switch s { case .restingHeart: w.number(v); case .variation: w.number(v); case .breathing: w.number(v, 1); case .wristTemp: w.warmer(v); case .oxygen: w.number(v) + "%" } }
    private func about(_ s: Sign) -> String { switch s { case .restingHeart: "Beats a minute at rest. It often goes up after alcohol, a short night, or before a cold."; case .variation: "How much the time between heartbeats changes, in thousandths of a second. More is usually a sign of rest."; case .breathing: "Breaths a minute while asleep. It hardly changes for most people."; case .wristTemp: "How far your wrist was from its usual warmth. A warm room or a late meal can raise it."; case .oxygen: "Oxygen in your blood while asleep. A loose watch can read too low." } }
}
struct FieldRange: View {
    let position: Double, inside: Bool
    var body: some View {
        GeometryReader { g in
            let x = { (p: Double) in g.size.width * CGFloat(min(1, max(0, (p + 0.6) / 2.2))) }
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18)).frame(height: 8)
                Capsule().fill(LinearGradient(colors: [Color(hex: 0x17C7AE), Color(hex: 0x8CF3C6)], startPoint: .leading, endPoint: .trailing)).frame(width: x(1) - x(0), height: 16).offset(x: x(0))
                Circle().fill(inside ? .white : Color(hex: 0xFFB45C)).overlay { Circle().strokeBorder(Color(hex: 0x04403B), lineWidth: 3) }.frame(width: 21, height: 21).offset(x: min(g.size.width - 21, max(0, x(position) - 10.5)))
            }.frame(maxHeight: .infinity)
        }.frame(height: 22).accessibilityHidden(true)
    }
}

// MARK: Something unusual

struct UnusualView: View {
    @Environment(AppModel.self) private var m
    let day: Day
    private let reasons = ["Short night", "Alcohol", "Hard workout", "Late meal", "Travel", "Hot room", "Feeling ill", "Stress", "New medicine"]
    var body: some View {
        let a = m.a, w = a.words
        SubjectPage(tone: .menopause, title: "Different today") {
            if let u = a.unusual(day) {
                HeroTitle(w.unusualTitle(u))
                HeroText(u.nights > 1 ? "This is night \(u.nights) in a row. Each bar shows how far it was from your usual." : "Each bar shows how far last night was from your usual.")
                VStack(spacing: 18) { ForEach(u.signs) { s in FarBar(reading: s, words: w) } }.padding(.top, 22)
                HeroNote("PulseCore can’t tell you why. It isn’t a medical check.")
            } else { HeroTitle("Nothing unusual now"); HeroText("Your overnight signs are back in your usual range.") }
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
            Text("Usually \(usual)").font(.subheadline).opacity(0.88)
        }.accessibilityElement(children: .combine)
    }
    private var usual: String { let u = reading.usual; return switch reading.sign { case .wristTemp: "within \(words.warmer((u.high - u.low) / 2).dropFirst())"; case .breathing: "\(words.number(u.low, 1)) to \(words.number(u.high, 1))"; default: "\(words.number(u.low)) to \(words.number(u.high))" } }
}
