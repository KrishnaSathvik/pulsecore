#if DEBUG
import SwiftUI
import PulseEngine
import HealthKit

/// Used only by tests and for taking pictures. Never part of the app people get.
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    static func has(_ s: String) -> Bool { args.contains(s) }
    static func value(_ s: String) -> String? { args.firstIndex(of: s).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } }
    static var question: String?
    static var draft: LabDraft?

    /// First open with made-up data in place of Apple Health: full, learning, newwatch, phone or refused.
    static let pretend = value("-case")
    static func data(_ k: String, _ now: Date, _ cal: Calendar) -> Dataset {
        guard k != "refused" else { return Dataset() }
        var (d, _) = Example.make(now: now, calendar: cal, kind: k == "learning" ? .newcomer : .everyday)
        guard k == "phone" || k == "newwatch" else { d.pressure = []; return d }
        let t = Day(now, cal), phone: Set<Metric> = [.steps, .distance, .flights, .walkingSpeed, .stepLength, .steadiness, .stairsUp, .headphones]
        d.days = d.days.mapValues { $0.filter { phone.contains($0.key) } }
        d.sleep = []; d.recordings = []; d.beats = []; d.pressure = []; d.flow = [:]
        d.workouts = d.workouts.filter { $0.activity == .walk && t - Day($0.start, cal) > 2 }.map { var w = $0; w.heart = []; w.pace = []; w.kcal = nil; w.source = "iPhone"; return w }.suffix(2)
        d.heart = d.heart.mapValues { var h = $0; h.bins = h.bins.map { _ in 0 }; h.low = h.low.map { _ in 0 }; h.high = h.high.map { _ in 0 }; return h }
        if k == "newwatch" { d.set(.restingHeart, t, 58); d.workouts = [] }
        d.sources = [.init(name: "iPhone", device: nil, kinds: ["Steps"], first: t - 400, last: t, count: 9_000)]
        return d
    }
    static func model() -> AppModel {
        guard has("-test") else { return AppModel() }
        let store = Store(folder: URL.temporaryDirectory.appending(path: "test-store", directoryHint: .isDirectory))
        if has("-clean") { store.removeEverything(); UserDefaults.standard.removeObject(forKey: "toldUnusual") }
        return AppModel(store: store, now: value("-now").map { date($0) })
    }
    /// Local time, so the pictures say the same on every machine.
    static func date(_ s: String) -> Date { let f = DateFormatter(); f.locale = .init(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"; return f.date(from: s) ?? .now }

    /// True when the app was opened straight into a state and must not load anything itself.
    static func run(_ m: AppModel) async -> Bool {
        guard has("-test") else { return false }
        if has("-seed") { await Seed.run() }
        if has("-tall") { await Tall.run(); return true }
        if has("-stand"), let k = pretend { await m.stand(in: k); m.closeTip("today"); await m.refresh(); return true }
        guard let k = value("-example") else { return false }
        let shot = value("-shot").flatMap { n in Gallery.all.first { $0.name == n } }
        await m.showExample(Example.Kind(rawValue: k) ?? .everyday) { if shot != nil { $0.settings.tipsSeen = ["today", "body", "training", "journal", "recovery"] }; shot?.adjust(&$0) }
        shot?.go(m)
        return true
    }
}

/// Every screen worth a picture, by name.
struct Shot {
    var name: String
    var kind = Example.Kind.everyday
    var now = "2026-12-30T07:24"
    var tab = Tab_.today
    var route: ((AppModel) -> Route?)?
    var sheet: Sheet?
    var adjust: (inout Records) -> Void = { _ in }
    var before: () -> Void = {}
    func go(_ m: AppModel) { before(); m.tab = tab; if let r = route?(m) { m.paths[tab] = [r] }; m.sheet = sheet }
}
enum Gallery {
    static func model(_ s: Shot) async -> AppModel { let m = AppModel(store: Store(folder: URL.temporaryDirectory.appending(path: "tall")), now: Launch.date(s.now)); Launch.question = nil; Launch.draft = nil; await m.showExample(s.kind) { $0.settings.tipsSeen = ["today", "body", "training", "journal", "recovery"]; s.adjust(&$0) }; return m }
    static let d = Day(year: 2026, month: 12, day: 30), eve = "2026-12-29T20:40"
    static func workout(_ a: Activity) -> (AppModel) -> Route? { { m in m.a.data.workouts.last { $0.activity == a }.map { .workout($0.id) } } }
    static let all: [Shot] = [
        Shot(name: "today"), Shot(name: "today-first-time", adjust: { $0.settings.tipsSeen = nil }), Shot(name: "today-evening", now: eve), Shot(name: "today-learning", kind: .newcomer), Shot(name: "today-unusual", kind: .unusual), Shot(name: "today-words", adjust: { $0.settings.showNumbers = false }),
        Shot(name: "today-break", adjust: { $0.breaks = [.init(reason: .ill, from: d - 1, to: d + 3)] }), Shot(name: "today-pregnant", kind: .pregnant),
        Shot(name: "recovery", route: { _ in .recovery(d) }), Shot(name: "unusual", kind: .unusual, route: { _ in .unusual(d) }),
        Shot(name: "body", tab: .body), Shot(name: "body-first-time", tab: .body, adjust: { $0.settings.tipsSeen = nil }), Shot(name: "body-everything", tab: .body, adjust: { $0.settings.follows.formUnion([.food, .cycle, .pressure, .medicines]) }),
        Shot(name: "sleep", tab: .body, route: { _ in .sleep(d) }), Shot(name: "sleep-over-time", tab: .body, route: { _ in .sleepTime }), Shot(name: "sleep-tonight", now: eve, tab: .body, route: { _ in .tonight }),
        Shot(name: "heart", tab: .body, route: { _ in .heart(d) }), Shot(name: "heartbeat-variation", tab: .body, route: { _ in .variation }), Shot(name: "heart-recordings", tab: .body, route: { _ in .recordings }), Shot(name: "heart-recording", tab: .body, route: { m in m.a.data.recordings.last.map { .recording($0.id) } }),
        Shot(name: "blood-pressure", tab: .body, route: { _ in .pressure }), Shot(name: "add-blood-pressure", tab: .body, sheet: .addPressure),
        Shot(name: "energy", tab: .body, route: { _ in .energy(d) }), Shot(name: "stress-day", tab: .body, route: { _ in .stressDay(d - 1) }), Shot(name: "breathe", tab: .body, sheet: .breathe), Shot(name: "movement", tab: .body, route: { _ in .movement }), Shot(name: "add-to-body", tab: .body, sheet: .follow),
        Shot(name: "training", tab: .training), Shot(name: "training-first-time", tab: .training, adjust: { $0.settings.tipsSeen = nil }), Shot(name: "workouts", tab: .training, route: { _ in .workouts }), Shot(name: "workout-run", tab: .training, route: workout(.run)), Shot(name: "workout-strength", tab: .training, route: workout(.strength)),
        Shot(name: "add-workout", tab: .training, sheet: .add), Shot(name: "start-workout", tab: .training, sheet: .start), Shot(name: "past-workout", tab: .training, sheet: .past),
        Shot(name: "strength", tab: .training, route: { _ in .strength }), Shot(name: "exercise", tab: .training, route: { _ in .exercise("squat") }), Shot(name: "lifting", tab: .training, sheet: .lift("Squat day")), Shot(name: "fitness", tab: .training, route: { _ in .fitness }),
        Shot(name: "weight", tab: .body, route: { _ in .weight }), Shot(name: "add-weight", tab: .body, sheet: .addWeight), Shot(name: "food", tab: .body, route: { _ in .food }), Shot(name: "add-food", tab: .body, sheet: .addFood), Shot(name: "cycle", tab: .body, route: { _ in .cycle }),
        Shot(name: "pregnancy", kind: .pregnant, tab: .body, route: { _ in .pregnancy }), Shot(name: "after-birth", kind: .afterBirth, tab: .body, route: { _ in .pregnancy }), Shot(name: "menopause", kind: .menopause, tab: .body, route: { _ in .menopause }), Shot(name: "medicines", tab: .body, route: { _ in .medicines }, adjust: { $0.settings.follows.insert(.medicines) }),
        Shot(name: "labs", tab: .body, route: { _ in .labs }), Shot(name: "lab-result", tab: .body, route: { _ in .lab("ldl") }), Shot(name: "lab-report", tab: .body, route: { m in m.records.labs.last.map { .labReport($0.id) } }), Shot(name: "add-lab", tab: .body, sheet: .addLab),
        Shot(name: "check-lab", tab: .body, sheet: .addLab, before: { let r = LabReader.read(LabDraft.sample); Launch.draft = .init(day: r.day ?? d, lab: r.lab ?? "", rows: r.found.map { .init(value: $0.value, line: $0.line) }) }),
        Shot(name: "journal", tab: .journal), Shot(name: "journal-first-time", tab: .journal, adjust: { $0.settings.tipsSeen = nil }), Shot(name: "check-in", now: eve, tab: .journal, sheet: .checkIn(d - 1)), Shot(name: "day", tab: .journal, route: { _ in .day(d - 1) }), Shot(name: "edit-check-in", tab: .journal, route: { _ in .habits }),
        Shot(name: "patterns", tab: .journal, route: { _ in .patterns }), Shot(name: "pattern", tab: .journal, route: { _ in .pattern("walk|fallAsleep") }), Shot(name: "try-it", tab: .journal, route: { _ in .trials }), Shot(name: "trying-it", tab: .journal, route: { m in m.records.trials.last.map { .trial($0.id) } }), Shot(name: "what-you-found", tab: .journal, route: { m in m.records.trials.first.map { .trial($0.id) } }),
        Shot(name: "try-something", tab: .journal, sheet: .newTrial("read", .sleepLength), adjust: { $0.trials.removeLast() }),
        Shot(name: "look-back-week", tab: .body, route: { _ in .lookBack }), Shot(name: "over-the-years", tab: .body, route: { _ in .years }),
        Shot(name: "ask", tab: .ask), Shot(name: "ask-answer", tab: .ask, before: { Launch.question = "Why is my recovery like this?" }),
        Shot(name: "you", sheet: .you), Shot(name: "about-you", route: { _ in .about }), Shot(name: "choose-what-you-see", route: { _ in .follows }), Shot(name: "goals", route: { _ in .goals }), Shot(name: "break", route: { _ in .breaks }), Shot(name: "reminders", route: { _ in .reminders }, adjust: { $0.settings.reminders.morning = true; $0.settings.reminders.bedtime = true }),
        Shot(name: "apple-health", route: { _ in .health }), Shot(name: "privacy", route: { _ in .privacy }), Shot(name: "how-it-works", route: { _ in .how })
    ]
}

/// Pictures of whole screens, top to bottom, saved as files.
enum Tall {
    static func run() async {
        let out = URL.documentsDirectory.appending(path: "tall"), dark = Launch.has("-dark"), big = Launch.has("-big"), only = Launch.value("-only").map { Set($0.split(separator: ",").map(String.init)) }
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        for s in Gallery.all where only?.contains(s.name) ?? true {
            let m = await Gallery.model(s); s.go(m); m.sheet = nil
            await draw((s.name, s.sheet.map { AnyView(SheetView(sheet: $0).environment(m)) } ?? AnyView(MainTabs().environment(m)), s.sheet == nil ? 285 : 150), scene, out, dark, big)
        }
        for (n, v) in starts() where only?.contains(n) ?? true { let m = AppModel(store: Store(folder: URL.temporaryDirectory.appending(path: "tall")), now: Launch.date(now)); await draw((n, AnyView(v.environment(m)), 120), scene, out, dark, big) }
        // The first day of four kinds of people: nothing in them is an example, so no black bar on top.
        for (n, k, t, seen) in firsts where only?.contains(n) ?? true {
            let m = AppModel(store: Store(folder: URL.temporaryDirectory.appending(path: "tall")), now: Launch.date(now)); await m.stand(in: k); if seen { m.closeTip("today"); m.closeTip("body"); await m.refresh() }; m.tab = t
            await draw((n, AnyView(MainTabs().environment(m)), 235), scene, out, dark, big)
        }
        try? Data().write(to: out.appending(path: "done"))
    }
    static let now = "2026-12-30T07:24"
    static let firsts: [(String, String, Tab_, Bool)] = [("first-day-full", "full", .today, false), ("first-day-new-watch", "newwatch", .today, false), ("first-day-no-watch", "phone", .today, false), ("first-day-not-shared", "refused", .today, false), ("body-no-watch", "phone", .body, true), ("body-not-shared", "refused", .body, true), ("training-not-shared", "refused", .training, true)]
    static func starts() -> [(String, AnyView)] {
        [("start-welcome", AnyView(NavigationStack { WelcomeView(next: {}, example: {}) })), ("start-health", AnyView(NavigationStack { ConnectView(go: {}, skip: {}) })), ("start-about", AnyView(NavigationStack { AboutStep(profile: .constant(Profile()), metric: .constant(false)) {} })),
         ("start-ready-full", ready(.ready)), ("start-ready-some-nights", ready(.nights(5))), ("start-ready-new-watch", ready(.newWatch)), ("start-ready-no-watch", ready(.phone)), ("start-ready-not-shared", ready(.nothing))]
    }
    static func ready(_ h: AppModel.Have) -> AnyView { AnyView(NavigationStack { FirstDayStep(have: h) {} }) }
    static func host(_ v: AnyView, _ big: Bool) -> UIHostingController<AnyView> { UIHostingController(rootView: AnyView(v.environment(\.wholePage, true).dynamicTypeSize(big ? .accessibility2 : .large).tint(Ink.act).transaction { $0.disablesAnimations = true })) }
    static func draw(_ x: (String, AnyView, CGFloat), _ scene: UIWindowScene, _ out: URL, _ dark: Bool, _ big: Bool) async {
        let w = UIWindow(windowScene: scene), h = host(x.1, big)
        // The simulator can't draw a picture taller than 2,730 points, so long pages are drawn in parts and joined.
        let most: CGFloat = 2600, bars: CGFloat = 152, foot: CGFloat = 112, page = WholePage.shared
        page.heights = [:]; page.shift = 0
        w.overrideUserInterfaceStyle = dark ? .dark : .light; w.frame = .init(x: 0, y: 0, width: 402, height: most); h.view.frame = w.bounds
        h.additionalSafeAreaInsets = .init(top: max(0, 62 - w.safeAreaInsets.top), left: 0, bottom: 0, right: 0)
        w.rootViewController = h; w.makeKeyAndVisible(); try? await Task.sleep(for: .milliseconds(350))
        let tall = max(874, page.height + x.2 + (big ? 70 : 0)), view = min(most, tall)
        w.frame.size.height = view; try? await Task.sleep(for: .milliseconds(850))
        let f = UIGraphicsImageRendererFormat(); f.scale = 2
        func shot() -> UIImage { UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: true) } }
        var parts: [(UIImage, CGFloat, CGFloat, CGFloat)] = [(shot(), 0, 0, tall > most ? view - foot : view)], done = tall > most ? view - foot : tall
        while done < tall {
            page.shift = min(tall - view, done - bars); let last = page.shift == tall - view, end = last ? view : view - foot
            try? await Task.sleep(for: .milliseconds(500)); parts.append((shot(), done - page.shift, done, end)); done = end + page.shift
        }
        page.shift = 0
        let img = UIGraphicsImageRenderer(size: .init(width: 402, height: tall), format: f).image { c in
            for (p, from, at, end) in parts { c.cgContext.saveGState(); c.cgContext.clip(to: .init(x: 0, y: at, width: 402, height: end - from)); p.draw(at: .init(x: 0, y: at - from)); c.cgContext.restoreGState() }
        }
        try? img.jpegData(compressionQuality: 0.86)?.write(to: out.appending(path: "\(x.0)\(big ? "-large-text" : "")-\(dark ? "dark" : "light").jpg"), options: .atomic)
        w.isHidden = true; w.rootViewController = nil
    }
}

/// Puts two months of made-up nights and days into the simulator's own Health app, so reading Health can be tested for real.
enum Seed {
    static func run() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let s = HKHealthStore(), now = Date.now, cal = Calendar.current, (d, _) = Example.make(now: now, calendar: cal), t = Day(now, cal)
        let q: [(Metric, HKQuantityTypeIdentifier, HKUnit)] = [(.restingHeart, .restingHeartRate, HKUnit.count().unitDivided(by: .minute())), (.variation, .heartRateVariabilitySDNN, .secondUnit(with: .milli)), (.breathing, .respiratoryRate, HKUnit.count().unitDivided(by: .minute())), (.steps, .stepCount, .count())]
        let sleep = HKCategoryType(.sleepAnalysis), hr = HKQuantityType(.heartRate)
        do { try await s.requestAuthorization(toShare: Set(q.map { HKQuantityType($0.1) } + [sleep, hr, HKObjectType.workoutType()] as [HKSampleType]), read: []) } catch { return }
        var out: [HKSample] = []
        for x in days(t - 60, t) {
            for (m, id, u) in q { if let v = d[m, x] { let a = x.date(cal, hour: m == .steps ? 12 : 4); if a < now { out.append(HKQuantitySample(type: .init(id), quantity: .init(unit: u, doubleValue: v), start: a, end: a.addingTimeInterval(60))) } } }
            if let h = d.heart[x] { for i in stride(from: 0, to: 288, by: 3) where h.bins[i] > 0 { let a = x.date(cal).addingTimeInterval(Double(i) * 300); if a < now { out.append(HKQuantitySample(type: hr, quantity: .init(unit: q[0].2, doubleValue: Double(h.bins[i])), start: a, end: a)) } } }
        }
        for n in d.sleep where Day(n.end, cal) >= t - 60 { for p in n.pieces { let v: HKCategoryValueSleepAnalysis = switch p.stage { case .awake: .awake; case .rem: .asleepREM; case .light: .asleepCore; case .deep: .asleepDeep; case .asleep: .asleepUnspecified }; out.append(HKCategorySample(type: sleep, value: v.rawValue, start: p.start, end: p.end)) } }
        try? await s.save(out)
        UserDefaults.standard.set(out.count, forKey: "seeded")
    }
}
#endif
