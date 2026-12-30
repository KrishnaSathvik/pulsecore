import SwiftUI
import PulseEngine

/// First open: what this app is, connect Apple Health, and what works from today. One more question only if Health can't answer it.
struct StartFlow: View {
    @Environment(AppModel.self) private var m
    enum Step: Int, Hashable { case health, about, ready }
    @State private var path: [Step] = []
    @State private var draft = Records()
    @State private var asking = false
    @State private var opening = false

    var body: some View {
        NavigationStack(path: $path) {
            WelcomeView(opening: opening, next: { path = [.health] }, example: { opening = true; Task { await m.showExample() } })
                .navigationDestination(for: Step.self) { s in
                    switch s {
                    case .health: ConnectView(busy: asking, go: { Task { await connect() } }, skip: { path.append(.about) })
                    case .about: AboutStep(profile: $draft.profile, metric: $draft.settings.metric) { path.append(.ready) }
                    case .ready: FirstDayStep(have: m.have, importing: m.importing, busy: opening) { opening = true; let r = draft; Task { await m.finishStart(r) } }
                    }
                }
        }
        .tint(Ink.act)
        .onAppear { draft.settings.metric = Locale.current.measurementSystem != .us; m.meetWatch() }
    }
    private func connect() async {
        asking = true; defer { asking = false }
        await m.askHealth(draft.settings.follows)
        let p = await m.healthProfile()
        draft.profile.birthYear = p.birthYear; draft.profile.sex = p.sex; draft.profile.height = p.height
        // Reading starts now, so the last page can say what is really there.
        Task { await m.readHealth() }
        if path.last == .health { path.append(p.birthYear == nil || p.sex == .unsaid ? .about : .ready) }
    }
}

struct WelcomeView: View {
    var opening = false
    let next: () -> Void, example: () -> Void
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 16) {
                Label("PulseCore", systemImage: "heart.fill").font(.headline).labelStyle(.titleAndIcon).foregroundStyle(Tone.heart.text)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your sleep, heart and energy, explained").font(.largeTitle.weight(.bold)).accessibilityAddTraits(.isHeader)
                    Text("A health app for iPhone and Apple Watch. It reads Apple Health and tells you in plain words how you’re doing.").font(.body).foregroundStyle(Ink.sub)
                }.fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 12) {
                    WelcomeRecovery()
                    let two = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
                    two { WelcomeSleep(); WelcomeHelps() }.fixedSize(horizontal: false, vertical: true)
                }.padding(.top, 2)
                Text("Also inside: workouts, strength, stress, a short journal and your lab results.").font(.subheadline).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true)
                Label("No account. Your data stays on this iPhone.", systemImage: "lock.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Tone.recovery.text).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button("Get started", action: next).buttonStyle(MainButton())
                Button(opening ? "Opening the example" : "See an example", action: example).buttonStyle(QuietButton()).disabled(opening).accessibilityIdentifier("welcomeExample")
            }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 8).background { Ink.page.opacity(0.94).ignoresSafeArea() }
        }
        .background { Ink.page.overlay(alignment: .top) { LinearGradient(colors: [Tone.recovery.mark.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom).frame(height: 420) }.ignoresSafeArea() }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }
}
/// The three pieces on the first screen are the real parts of the app with a made-up person's numbers.
private struct WelcomeRecovery: View {
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let line = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
        line {
            ZStack {
                Circle().stroke(.white.opacity(0.18), lineWidth: 11)
                Circle().trim(from: 0, to: 0.74).stroke(LinearGradient(colors: [Tone.recovery.mark, Color(hex: 0x8CF3C6)], startPoint: .bottom, endPoint: .top), style: .init(lineWidth: 11, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("74").font(.system(size: 34, weight: .bold)).tracking(-1)
            }.frame(width: 92, height: 92)
            VStack(alignment: .leading, spacing: 3) {
                Text("How rested you are").font(.subheadline.weight(.semibold)).opacity(0.88)
                Text("You’re well recovered").font(.title3.weight(.bold))
                Text("You slept as long as usual and your heart is resting well.").font(.subheadline).opacity(0.88)
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.foregroundStyle(.white).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Tone.recovery.field, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityElement(children: .combine)
    }
}
private struct WelcomeSleep: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("How you slept").font(.subheadline.weight(.semibold)).opacity(0.88)
            Text("7h 12m").font(.title.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 8)
            MiniNight(night: Example.oneNight).frame(height: 46)
            Text("Lower means deeper sleep").font(.caption.weight(.medium)).opacity(0.86)
        }.foregroundStyle(.white).padding(16).frame(maxWidth: .infinity, minHeight: 158, alignment: .topLeading).background(Tone.sleep.field, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityElement(children: .combine)
    }
}
private struct WelcomeHelps: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("What helps you").font(.subheadline.weight(.semibold)).opacity(0.88)
            Text("Asleep faster on days you walked").font(.headline).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            VStack(alignment: .leading, spacing: 8) { bar("Walked", 12, 21, Color(hex: 0x9CF5B4)); bar("Didn’t walk", 21, 21, Color(hex: 0x9CC9FF)) }
        }.foregroundStyle(.white).padding(16).frame(maxWidth: .infinity, minHeight: 158, alignment: .topLeading).background(Tone.pattern.field, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityElement(children: .combine)
    }
    private func bar(_ t: String, _ v: Double, _ top: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack { Text(t); Spacer(minLength: 4); Text("\(Int(v)) min").fontWeight(.semibold) }.font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            GeometryReader { g in Capsule().fill(c).frame(width: g.size.width * CGFloat(v / top)) }.frame(height: 9)
        }
    }
}

/// The top of each step: what it is about, in one title and one line.
struct StepHead: View {
    let title: String, text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { Text(title).font(.largeTitle.weight(.bold)).accessibilityAddTraits(.isHeader); Text(text).font(.body).foregroundStyle(Ink.sub) }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
    }
}
struct StepPage<C: View>: View {
    let button: String
    var busy = false
    var later: (String, () -> Void)?
    let go: () -> Void
    @ViewBuilder var content: C
    var body: some View {
        PageScroll { VStack(alignment: .leading, spacing: 18) { content }.padding(.horizontal, 16).padding(.vertical, 8) }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 4) {
                    Button(action: go) { if busy { ProgressView().tint(Ink.page) } else { Text(button) } }.buttonStyle(MainButton()).disabled(busy)
                    if let later { Button(later.0, action: later.1).font(.headline).foregroundStyle(Ink.act).frame(maxWidth: .infinity, minHeight: 46) }
                }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, later == nil ? 10 : 0).background { Ink.page.opacity(0.94).ignoresSafeArea() }
            }
            .background(Ink.page)
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct ConnectView: View {
    var busy = false
    let go: () -> Void, skip: () -> Void
    private let list: [(Topic, String, String)] = [
        (.sleep, "Sleep", "How long, how deep, and when to go to bed"), (.heart, "Heart", "Your resting heart rate, and when it changes"), (.energy, "Energy and stress", "Your best hours and your tense ones"),
        (.movement, "Movement", "Steps, walking and daylight"), (.training, "Training", "Workouts, and whether you do too much or too little")
    ]
    var body: some View {
        StepPage(button: "Connect Apple Health", busy: busy, later: ("Not now", skip), go: go) {
            StepHead(title: "Connect Apple Health", text: "Your iPhone and Apple Watch already save your sleep, heart rate and steps in the Health app. PulseCore reads them and explains them.")
            Group_(title: "What you get") { ForEach(list, id: \.0) { t, n, s in Row(icon: t.symbol, tint: t.tone.text, title: n, detail: s) { EmptyView() } } }
            Text("Next, your iPhone asks what to share. Turn on everything to see all of this. You can change it at any time.").font(.subheadline).foregroundStyle(Ink.sub).padding(.horizontal, 6)
            Label("It stays on this iPhone. Not even we can see it.", systemImage: "lock.fill").font(.subheadline.weight(.medium)).foregroundStyle(Tone.recovery.text).padding(.horizontal, 6)
        }
    }
}

struct AboutStep: View {
    @Binding var profile: Profile
    @Binding var metric: Bool
    let next: () -> Void
    var body: some View {
        StepPage(button: "Continue", go: next) {
            StepHead(title: "A little about you", text: "Age and sex change what counts as a hard workout and how much sleep is right for you. You can leave them out.")
            AboutFields(profile: $profile, metric: $metric, short: true)
        }
    }
}
struct AboutFields: View {
    @Binding var profile: Profile
    @Binding var metric: Bool
    /// The start asks only for what changes the first answers.
    var short = false
    var body: some View {
        let year = Calendar.current.component(.year, from: .now), w = Words(metric: metric, calendar: .current)
        Group_ {
            Row(title: "Birth year", stacks: true) { Picker("Birth year", selection: $profile.birthYear) { Text("Not set").tag(Int?.none); ForEach((year - 100...year - 13).reversed(), id: \.self) { Text(String($0)).tag(Int?.some($0)) } }.labelsHidden().fixedSize() }
            Row(title: "Sex", stacks: true) { Picker("Sex", selection: $profile.sex) { Text("Not set").tag(Sex.unsaid); Text("Female").tag(Sex.female); Text("Male").tag(Sex.male) }.labelsHidden().fixedSize() }
            if !short { Row(title: "Height", stacks: true) { Picker("Height", selection: $profile.height) { Text("Not set").tag(Double?.none); ForEach(heights, id: \.self) { Text(w.height($0)).tag(Double?.some($0)) } }.labelsHidden().fixedSize() }
            Row(title: "Units", stacks: true) { Picker("Units", selection: $metric) { Text("Miles, pounds").tag(false); Text("Kilometers, kilos").tag(true) }.labelsHidden().fixedSize() } }
        }.tint(Ink.act)
    }
    private var heights: [Double] {
        var h = metric ? stride(from: 120.0, through: 220, by: 1).map { $0 } : stride(from: 48.0, through: 87, by: 1).map { ($0 * 2.54 * 10).rounded() / 10 }
        if let v = profile.height, !h.contains(v) { h.append(v); h.sort() }
        return h
    }
}

/// What the person can use from today, and what comes later. It depends on what Apple Health really has.
struct FirstDayStep: View {
    let have: AppModel.Have
    var importing = AppModel.Import.idle
    var busy = false
    let done: () -> Void
    var body: some View {
        let reading = if case .reading = importing { true } else { false }
        StepPage(button: "Open PulseCore", busy: busy, go: done) {
            if reading, case .reading(let p, let t) = importing {
                StepHead(title: "One moment", text: "Your iPhone is reading your history. You can already go on. This is what each tab is for.")
                Tour()
                ImportCard(share: p, text: t)
            } else {
                let w = Self.words(have)
                StepHead(title: w.0, text: w.1)
                if have == .ready { Tour() } else { ComingUp(have: have) }
            }
        }.animation(.smooth, value: reading)
    }
    static func words(_ h: AppModel.Have) -> (String, String) {
        switch h {
        case .ready: ("Everything is ready", "You already have enough nights for all of it. Here is what each tab is for.")
        case .nights(let n): ("Most of it works today", "Recovery needs \(Usual.need) nights with your watch on. You have \(n), so \(Usual.need - n == 1 ? "one more" : "\(Usual.need - n) more") to go.")
        case .newWatch: ("Wear your watch tonight", "Your steps and workouts are here now. Sleep and heart fill in overnight.")
        case .phone: ("A lot works with just your iPhone", "Sleep, heart and energy need an Apple Watch. Everything else starts today.")
        case .nothing: ("You can start right away", "Nothing came in from Apple Health. Today shows you how to share it when you like.")
        }
    }
}
/// What each tab is for, in the same order and with the same symbols as the tabs.
private struct Tour: View {
    var body: some View {
        Group_ {
            Row(icon: "sun.horizon.fill", tint: Tone.recovery.text, title: "Today", detail: "How rested you are, and what is different") { EmptyView() }
            Row(icon: "heart.fill", tint: Tone.heart.text, title: "Body", detail: "Sleep, heart, energy and more, one page each") { EmptyView() }
            Row(icon: "figure.run", tint: Tone.training.text, title: "Training", detail: "Your workouts, and if you’re doing enough") { EmptyView() }
            Row(icon: "book.closed.fill", tint: Tone.pattern.text, title: "Journal", detail: "Note your days and learn what helps you") { EmptyView() }
            Row(icon: "text.bubble.fill", tint: Tone.pattern.text, title: "Ask", detail: "Ask about your own data in your own words") { EmptyView() }
        }
    }
}
/// Today, tomorrow, in two weeks: when each thing starts to work.
struct ComingUp: View {
    let have: AppModel.Have
    struct Stop: Identifiable { var when: String, icon: String, tone: Tone, title: String, text: String; var id: String { when } }
    static func stops(_ h: AppModel.Have) -> [Stop] {
        let own = Stop(when: "Today", icon: "checkmark", tone: .training, title: h == .nothing ? "Your journal, workouts and lab results" : "Steps, workouts, journal and lab results", text: h == .nothing ? "You add these yourself. None of them needs Apple Health." : "Steps come from your iPhone. The rest you start or add here.")
        let habits = Stop(when: "After about 3 weeks", icon: "sparkle.magnifyingglass", tone: .pattern, title: "What helps you", text: "Answer a few taps in Journal each day, and PulseCore shows what goes with your better days.")
        let two = Stop(when: "After \(Usual.need) nights", icon: "leaf.fill", tone: .recovery, title: "Recovery", text: "How rested you are each morning, next to what is usual for you.")
        return switch h {
        case .ready: []
        case .nights: [.init(when: "Today", icon: "checkmark", tone: .training, title: "Sleep, heart, steps and workouts", text: "Your journal and lab results too."), two, habits]
        case .newWatch: [own, .init(when: "Tomorrow morning", icon: "moon.stars.fill", tone: .sleep, title: "Your first night", text: "Sleep, heart rate and energy, if you wear your watch to bed."), two]
        case .phone: [own, habits, .init(when: "With an Apple Watch", icon: "applewatch", tone: .sleep, title: "Sleep, heart and recovery", text: "They fill in by themselves if you ever wear one.")]
        case .nothing: [own, .init(when: "Once you share Health", icon: "heart.fill", tone: .heart, title: "Sleep, heart, steps and energy", text: "Today shows where to turn it on."), habits]
        }
    }
    var body: some View {
        let s = Self.stops(have)
        VStack(spacing: 0) {
            ForEach(Array(s.enumerated()), id: \.element.id) { i, x in
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Image(systemName: x.icon).font(.body.weight(.bold)).foregroundStyle(.white).frame(width: 40, height: 40).background(x.tone.field, in: .circle)
                        if i < s.count - 1 { Capsule().fill(Ink.track).frame(width: 4).frame(minHeight: 22) }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(x.when).font(.subheadline.weight(.semibold)).foregroundStyle(x.tone.text)
                        Text(x.title).font(.headline).foregroundStyle(Ink.main)
                        Text(x.text).font(.subheadline).foregroundStyle(Ink.sub)
                    }.fixedSize(horizontal: false, vertical: true).padding(.bottom, i < s.count - 1 ? 18 : 0)
                    Spacer(minLength: 0)
                }.accessibilityElement(children: .combine)
            }
        }.padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
    }
}
