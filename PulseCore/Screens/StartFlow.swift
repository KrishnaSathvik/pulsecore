import SwiftUI
import PulseEngine

/// First open. Four short screens, one thing on each, and every one can be skipped.
struct StartFlow: View {
    @Environment(AppModel.self) private var m
    enum Step: Int, Hashable { case health, about, numbers }
    @State private var path: [Step] = []
    @State private var draft = Records()
    @State private var asking = false
    @State private var opening = false

    var body: some View {
        NavigationStack(path: $path) {
            WelcomeView(opening: opening, next: { path = [.health] }, example: { opening = true; Task { await m.showExample() } })
                .navigationDestination(for: Step.self) { s in
                    switch s {
                    case .health: ConnectView(follows: $draft.settings.follows, busy: asking, go: { Task { await ask() } }, skip: { path.append(.about) })
                    case .about: AboutStep(profile: $draft.profile, metric: $draft.settings.metric) { path.append(.numbers) }
                    case .numbers: NumbersStep(showNumbers: $draft.settings.showNumbers, busy: opening) { opening = true; let r = draft; Task { await m.finishStart(r) } }
                    }
                }
        }
        .tint(Ink.act)
        .onAppear { draft.settings.metric = Locale.current.measurementSystem != .us }
    }
    private func ask() async {
        asking = true; defer { asking = false }
        if HealthReader.available {
            try? await m.health.ask(draft.settings.follows)
            let p = await m.health.profile()
            draft.profile.birthYear = p.birthYear; draft.profile.sex = p.sex; draft.profile.height = p.height
        }
        // Skip works while Health is still answering, so this step may already be behind.
        if path.last == .health { path.append(.about) }
    }
}

struct WelcomeView: View {
    var opening = false
    let next: () -> Void, example: () -> Void
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var still
    private static let marks: [Analysis.RingMark] = (0..<144).map { i in
        let m = i * 10
        let night = m < 405 || m > 1390, active = (735..<765).contains(m) || (1085..<1120).contains(m)
        let k: Analysis.RingMark.Kind = night ? .asleep : active ? .moving : .resting
        let x = Double(i), heart: Double
        switch k { case .asleep: heart = 54 + 3 * sin(x / 3); case .moving: heart = 128; default: heart = 66 + 7 * sin(x / 2.3) + 4 * cos(x) }
        return .init(minute: m, kind: k, heart: heart)
    }
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            DayRing(marks: Self.marks, nowMinute: 444).frame(maxWidth: 330, maxHeight: 330).aspectRatio(1, contentMode: .fit)
                .overlay { Image(systemName: "heart.fill").font(.system(size: 54)).foregroundStyle(Tone.heart.mark.gradient).scaleEffect(grown && !still ? 1.06 : 1).animation(still ? nil : .easeInOut(duration: 1).repeatForever(), value: grown).accessibilityHidden(true) }
            Spacer(minLength: 12)
            VStack(spacing: 12) {
                Text("Your body, in plain words").font(.largeTitle.weight(.bold)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                Text("PulseCore turns what your watch already knows into short answers about your sleep, heart, energy and training.").font(.body).foregroundStyle(Ink.sub).multilineTextAlignment(.center)
                Label("Everything stays on this phone. No account.", systemImage: "lock.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Tone.recovery.text).padding(.top, 2)
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 18)
            VStack(spacing: 10) {
                Button("Get started", action: next).buttonStyle(MainButton())
                Button(opening ? "Opening the example" : "See an example first", action: example).buttonStyle(QuietButton()).disabled(opening)
            }
        }
        .padding(.horizontal, 24).padding(.bottom, 12)
        .background { Ink.page.overlay(alignment: .top) { LinearGradient(colors: [Tone.recovery.mark.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom).frame(height: 460) }.ignoresSafeArea() }
        .onAppear {
            #if DEBUG
            // A test waits for the screen to come to rest, and an endless animation never does.
            if Launch.has("-test") { return }
            #endif
            grown = true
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
    var skip: (() -> Void)?
    let go: () -> Void
    @ViewBuilder var content: C
    var body: some View {
        PageScroll { VStack(alignment: .leading, spacing: 18) { content }.padding(.horizontal, 16).padding(.vertical, 8) }
            .safeAreaInset(edge: .bottom) {
                Button(action: go) { if busy { ProgressView().tint(Ink.page) } else { Text(button) } }.buttonStyle(MainButton()).disabled(busy).padding(.horizontal, 24).padding(.vertical, 10).background { Ink.page.opacity(0.94).ignoresSafeArea() }
            }
            .background(Ink.page)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { if let skip { ToolbarItem(placement: .topBarTrailing) { Button("Skip", action: skip) } } }
    }
}

struct ConnectView: View {
    @Binding var follows: Set<Topic>
    var busy = false
    let go: () -> Void, skip: () -> Void
    private let list: [(Topic, String)] = [(.sleep, "How you slept and what your body did at night"), (.heart, "Resting heart rate and heart recordings"), (.energy, "Your best hours and your tense ones"), (.movement, "Steps, walking and daylight"), (.training, "Workouts and fitness")]
    var body: some View {
        StepPage(button: "Continue", busy: busy, skip: skip, go: go) {
            StepHead(title: "What should it look at?", text: "PulseCore reads these from Apple Health. Next, your iPhone asks you to confirm.")
            Group_(note: "You can change this at any time. More subjects, such as weight, cycle or lab results, can be added later if you want them.") {
                ForEach(list, id: \.0) { t, s in
                    Toggle(isOn: Binding { follows.contains(t) } set: { if $0 { follows.insert(t) } else { follows.remove(t) } }) { Row(icon: t.symbol, tint: t.tone.text, title: t.name, detail: s) { EmptyView() } }.tint(Tone.recovery.mark)
                }
            }
            Label("Nothing leaves this phone. Not even we can see it.", systemImage: "lock.fill").font(.subheadline.weight(.medium)).foregroundStyle(Tone.recovery.text).padding(.horizontal, 6)
        }
    }
}

struct AboutStep: View {
    @Binding var profile: Profile
    @Binding var metric: Bool
    let next: () -> Void
    var body: some View {
        StepPage(button: "Continue", skip: next, go: next) {
            StepHead(title: "A little about you", text: "Age and sex change what counts as a hard workout and how much sleep is recommended. Leave out what you like.")
            AboutFields(profile: $profile, metric: $metric)
        }
    }
}
struct AboutFields: View {
    @Binding var profile: Profile
    @Binding var metric: Bool
    var body: some View {
        let year = Calendar.current.component(.year, from: .now), w = Words(metric: metric, calendar: .current)
        Group_ {
            Row(title: "Birth year", stacks: true) { Picker("Birth year", selection: $profile.birthYear) { Text("Not set").tag(Int?.none); ForEach((year - 100...year - 13).reversed(), id: \.self) { Text(String($0)).tag(Int?.some($0)) } }.labelsHidden().fixedSize() }
            Row(title: "Sex", stacks: true) { Picker("Sex", selection: $profile.sex) { Text("Not set").tag(Sex.unsaid); Text("Female").tag(Sex.female); Text("Male").tag(Sex.male) }.labelsHidden().fixedSize() }
            Row(title: "Height", stacks: true) { Picker("Height", selection: $profile.height) { Text("Not set").tag(Double?.none); ForEach(heights, id: \.self) { Text(w.height($0)).tag(Double?.some($0)) } }.labelsHidden().fixedSize() }
            Row(title: "Units", stacks: true) { Picker("Units", selection: $metric) { Text("Miles, pounds").tag(false); Text("Kilometers, kilos").tag(true) }.labelsHidden().fixedSize() }
        }.tint(Ink.act)
    }
    private var heights: [Double] {
        var h = metric ? stride(from: 120.0, through: 220, by: 1).map { $0 } : stride(from: 48.0, through: 87, by: 1).map { ($0 * 2.54 * 10).rounded() / 10 }
        if let v = profile.height, !h.contains(v) { h.append(v); h.sort() }
        return h
    }
}

struct NumbersStep: View {
    @Binding var showNumbers: Bool
    var busy = false
    let done: () -> Void
    var body: some View {
        StepPage(button: "Open PulseCore", busy: busy, go: done) {
            StepHead(title: "Numbers, or just words?", text: "Some people like a score. Others feel better without one. Both get the same answers.")
            choice(true, "Words and numbers", "“You’re well recovered”, with a score from 1 to 99 next to what is usual for you.", "78")
            choice(false, "Only words", "“You’re well recovered”. No scores to watch or chase.", "Well")
            Text("You can switch at any time.").font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6)
        }
    }
    private func choice(_ v: Bool, _ t: String, _ d: String, _ big: String) -> some View {
        Button { showNumbers = v } label: {
            HStack(spacing: 16) {
                Text(big).font(.title.weight(.bold)).minimumScaleFactor(0.5).lineLimit(1).foregroundStyle(.white).frame(width: 78, height: 78).background(Tone.recovery.field, in: .circle)
                VStack(alignment: .leading, spacing: 4) { Text(t).font(.headline).foregroundStyle(Ink.main); Text(d).font(.subheadline).foregroundStyle(Ink.sub).multilineTextAlignment(.leading) }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: showNumbers == v ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(showNumbers == v ? Tone.recovery.text : Ink.axis)
            }.padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)).overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(showNumbers == v ? Tone.recovery.mark : .clear, lineWidth: 2.5) }
        }.buttonStyle(.plain).accessibilityAddTraits(showNumbers == v ? .isSelected : [])
    }
}
