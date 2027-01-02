import SwiftUI
import PulseEngine
import WidgetKit

/// The time forms start from. Only tests and pictures fix it.
enum Clock { static var fixed: Date?; static var now: Date { fixed ?? .now } }

@Observable final class AppModel {
    enum Phase { case opening, start, ready, damaged }
    enum Import: Equatable { case idle, reading(Double, String), failed }

    private(set) var phase = Phase.opening
    private(set) var records = Records()
    private(set) var data = Dataset()
    private(set) var a: Analysis
    private(set) var patterns: [Pattern] = []
    private(set) var isExample = false
    private(set) var importing = Import.idle
    var locked = false
    var tab = Tab_.today
    var paths: [Tab_: [Route]] = [:]
    var sheet: Sheet?
    /// An Apple Watch belongs to this iPhone, even if it has not recorded anything yet.
    var watchPaired = false
    /// Said once at the bottom of the screen after something was saved.
    var toast: String?

    let store: Store
    let calendar: Calendar
    private let fixedNow: Date?
    @ObservationIgnored private var mine: (Records, Dataset)?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private(set) lazy var health = HealthReader(calendar: calendar)
    @ObservationIgnored private(set) lazy var workout = WorkoutSession(self)
    @ObservationIgnored private lazy var watch = WatchLink(self)

    init(store: Store = .live, now: Date? = nil, calendar: Calendar = .current) {
        self.store = store; fixedNow = now; self.calendar = calendar; Clock.fixed = now
        a = Analysis(data: Dataset(), records: Records(), calendar: calendar, now: now ?? .now, use24: Self.use24)
    }
    static var use24: Bool { !(DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") ?? true) }
    var now: Date { fixedNow ?? .now }
    var today: Day { Day(now, calendar) }
    var words: Words { Words(metric: records.settings.metric, calendar: calendar, use24: Self.use24) }
    var showNumbers: Bool { records.settings.showNumbers }
    /// While someone is pregnant, comparing nights with "usual" only worries them.
    var expecting: Bool { records.follows(.pregnancy) && records.pregnancy.map { $0.born == nil } ?? false }
    /// What Apple Health can answer for this person. The first day and Today are built around it.
    typealias Have = HealthHas
    var have: Have { a.has(nothingFromHealth: !isExample && data.isEmpty, watchPaired: isExample || watchPaired) }
    func tip(_ id: String) -> Bool { !(records.settings.tipsSeen?.contains(id) ?? false) }
    func closeTip(_ id: String) { change { $0.settings.tipsSeen = ($0.settings.tipsSeen ?? []).union([id]) } }
    /// Today says what recovery means until its page has been opened, and for a week at most. After that a short link is enough.
    var explainRecovery: Bool { tip("recovery") && records.settings.recoveryMet.map { today - $0 < 7 } ?? true }
    func meetRecovery() { if records.settings.recoveryMet == nil { let t = today; change { $0.settings.recoveryMet = t } } }
    var isEvening: Bool { calendar.component(.hour, from: now) >= 18 }

    // MARK: Opening

    func open() async {
        guard phase == .opening else { return }
        // The system can open the app for a running workout while the phone is locked. The notes can be read once it is unlocked.
        await workout.bringBack(example: false)
        while !UIApplication.shared.isProtectedDataAvailable { try? await Task.sleep(for: .seconds(1)) }
        if store.hasUnreadableRecords { phase = .damaged; return }
        let s = store
        let (r, d) = await Task.detached { (s.loadRecords(), s.loadHealth()) }.value
        guard let r else { phase = .start; return }
        records = r; data = d ?? Dataset(); locked = r.settings.lock
        await refresh(); phase = .ready
        await showWhatWasGoingOn()
        startServices()
        await readHealth()
    }
    /// Puts a workout or sets that were cut off by the app closing back on the screen.
    func showWhatWasGoingOn() async {
        await workout.settle()
        if workout.running || workout.finished != nil { tab = .training; sheet = .live }
        else if let l = store.keptLifts { if l.example == isExample { tab = .training; sheet = .lift(nil) } else { store.keep(nil as KeptLifts?) } }
    }
    /// The app opened again, or a new day began.
    func wake() async {
        if phase == .damaged { phase = .opening; await open(); return }
        guard phase == .ready, !isExample else { return }
        if a.today != today || now.timeIntervalSince(a.now) > 600 { await refresh() }
        await readHealth()
    }
    private func startServices() {
        guard !isExample, fixedNow == nil else { return }
        watch.start()
        if !workout.running { WorkoutSession.removeOldCards() }
        Reminder.plan(self)
        let reader = health
        Task { [weak self] in await reader.observe { [weak self] in await self?.readHealth(quiet: true) } }
    }

    // MARK: Start

    func meetWatch() { if fixedNow == nil { watch.start() } }
    func askHealth(_ t: Set<Topic>) async {
        #if DEBUG
        if Launch.pretend != nil { return }
        #endif
        if HealthReader.available { try? await health.ask(t) }
    }
    func canAskHealth() async -> Bool {
        #if DEBUG
        if Launch.pretend != nil { return false }
        #endif
        return HealthReader.available ? await health.shouldAsk(records.settings.follows) : false
    }
    func healthProfile() async -> Profile {
        #if DEBUG
        if let k = Launch.pretend { var p = Profile(); if k == "full" { p.birthYear = today.year - 35; p.sex = .female; p.height = 168 }; return p }
        #endif
        return HealthReader.available ? await health.profile() : Profile()
    }
    func finishStart(_ r: Records) async {
        records = r; save(); await refresh(); phase = .ready; startServices()
        await readHealth()
    }
    #if DEBUG
    /// Straight to the first day of someone whose Apple Health holds `k`, for pictures.
    func stand(in k: String) async { data = Launch.data(k, now, calendar); watchPaired = k == "newwatch"; await refresh(); phase = .ready }
    private static var made: [String: (Dataset, Records)] = [:]
    #endif
    func showExample(_ kind: Example.Kind = .everyday, adjust: (inout Records) -> Void = { _ in }) async {
        if !isExample, workout.running { say("Finish your workout first"); return }
        if !isExample { mine = phase == .ready ? (records, data) : nil }
        let n = now, c = calendar
        #if DEBUG
        // Pictures open many screens in a row with the same made-up person.
        let key = "\(kind)\(n)"
        if Self.made[key] == nil { Self.made[key] = await Task.detached { Example.make(now: n, calendar: c, kind: kind) }.value }
        var (d, r) = Self.made[key]!
        #else
        var (d, r) = await Task.detached { Example.make(now: n, calendar: c, kind: kind) }.value
        #endif
        r.settings.metric = Locale.current.measurementSystem != .us
        adjust(&r)
        data = d; records = r; isExample = true
        d = Dataset(); await refresh(); paths = [:]; tab = .today; phase = .ready
    }
    func leaveExample() async {
        await dropWhatIsGoingOn()
        isExample = false; paths = [:]; tab = .today; sheet = nil; patterns = []
        if let m = mine { (records, data) = m; mine = nil; await refresh() } else { records = Records(); data = Dataset(); await refresh(); Glance.remove(); phase = .start }
    }

    // MARK: Changing things

    func change(_ f: (inout Records) -> Void) {
        f(&records)
        save()
        work?.cancel()
        work = Task { try? await Task.sleep(for: .milliseconds(120)); if !Task.isCancelled { await refresh() } }
    }
    private func save() {
        guard !isExample else { return }
        do { try store.save(records) } catch { toast = "This couldn’t be saved. Check that your iPhone has space left." }
    }
    func say(_ s: String) { toast = s }

    /// Works everything out again, away from the screen.
    func refresh() async {
        let d = data, r = records, c = calendar, n = now, u = Self.use24
        let next = await Task.detached(priority: .userInitiated) { Analysis(data: d, records: r, calendar: c, now: n, use24: u) }.value
        guard !Task.isCancelled else { return }
        a = next
        let p = await Task.detached(priority: .utility) { next.patterns() }.value
        guard !Task.isCancelled else { return }
        patterns = p
        let g = Glance(next, example: isExample)
        g.save(); WidgetCenter.shared.reloadAllTimelines()
        if !isExample { watch.send(g) }
    }

    // MARK: Apple Health

    func readHealth(quiet: Bool = false) async {
        #if DEBUG
        if let k = Launch.pretend, !isExample { if data.isEmpty { data = Launch.data(k, now, calendar); watchPaired = k != "phone" && k != "refused"; await refresh() }; return }
        #endif
        guard !isExample, HealthReader.available, importing == .idle || importing == .failed else { return }
        let first = data.isEmpty, old = data
        if first, !quiet { importing = .reading(0, "Reading Apple Health") }
        do {
            let new = try await health.read(into: old, follows: records.settings.follows, now: now) { [weak self] p, t in if first, !quiet { self?.importing = .reading(p, t) } }
            importing = .idle
            guard !isExample else { return }
            if new != data { data = new; let s = store; Task.detached { try? s.save(new) }; await refresh() }
        } catch { importing = first ? .failed : .idle }
    }
    func readAgain() async { guard !isExample else { return }; data = Dataset(); store.removeHealth(); await readHealth() }

    // MARK: Leaving

    private func dropWhatIsGoingOn() async { if workout.running { await workout.throwAway() }; workout.finished = nil; store.keep(nil as KeptWorkout?); store.keep(nil as KeptLifts?) }
    func deleteEverything() async {
        await dropWhatIsGoingOn()
        await health.stop(); Reminder.removeAll(); store.removeEverything(); Glance.remove(); watch.clear(); WidgetCenter.shared.reloadAllTimelines()
        records = Records(); data = Dataset(); patterns = []; isExample = false; mine = nil; paths = [:]; tab = .today; sheet = nil; locked = false
        await refresh(); Glance.remove(); phase = .start
    }

    // MARK: Going places

    func open(_ r: Route, in t: Tab_? = nil) { sheet = nil; if let t { tab = t }; paths[tab, default: []].append(r) }
    func go(_ t: Tab_) { sheet = nil; paths[t] = []; tab = t }
    func open(url: URL) {
        guard url.scheme == "pulsecore", phase == .ready else { return }
        switch url.host() {
        case "sleep": go(.body); open(.sleep(today), in: .body)
        case "recovery": go(.today); open(.recovery(today), in: .today)
        case "energy": go(.body); open(.energy(today), in: .body)
        case "checkin": go(.today); sheet = .checkIn(today)
        case "training": go(.training)
        case "workout": go(.training); if workout.running { sheet = .live }
        default: go(.today)
        }
    }

    // MARK: Small helpers used by many screens

    func pattern(_ id: String) -> Pattern? { patterns.first { $0.id == id } }
    var clearPatterns: [Pattern] { patterns.filter { $0.sure > .tooEarly } }
    func checkIn(_ d: Day) -> CheckIn { records.checkIns[d] ?? CheckIn() }
    func feel(_ f: Feeling) { change { var c = $0.checkIns[today] ?? CheckIn(); c.feeling = c.feeling == f ? nil : f; c.at = now; $0.checkIns[today] = c } }
    func runningTrial() -> Trial? { records.trials.first { !$0.ended && $0.last >= today - 1 } }
}
