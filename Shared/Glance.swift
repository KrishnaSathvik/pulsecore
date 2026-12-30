import Foundation
import PulseEngine

/// The few results that widgets, the Lock Screen and the watch show. Written by the phone, read by the rest.
nonisolated struct Glance: Codable, Hashable, Sendable {
    struct Bit: Codable, Hashable, Sendable { var stage: Int, from: Double, to: Double }
    struct Spot: Codable, Hashable, Sendable { var minute: Int, value: Double }
    var updated: Date
    var day: Int
    var isExample = false
    var numbers = true
    var recovery: Int?, usualLow: Int?, usualHigh: Int?
    var title: String, short: String, why: String
    var sleep: Double?, sleepWord: String?, asleepAt: String?, upAt: String?
    var night: [Bit] = []
    var rest: Int?, restLow: Int?, restHigh: Int?
    var energy: [Spot] = []
    var energyTitle: String?
    var bedtime: String?
    /// Minutes active this week by day, Monday first.
    var week: [Double] = []
    var habits: [String: String] = [:]

    static let group = "group.app.pulsecore"
    static var file: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appending(path: "glance.json") }
    static func load() -> Glance? { file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Glance.self, from: $0) } }
    func save() {
        guard let f = Self.file, let d = try? JSONEncoder().encode(self) else { return }
        try? d.write(to: f, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    static func remove() { if let f = file { try? FileManager.default.removeItem(at: f) } }
    /// True when it is about today. Widgets say so when it isn't.
    func isToday(_ now: Date = .now, _ cal: Calendar = .current) -> Bool { Day(now, cal).n == day }

    init(_ a: Analysis, example: Bool) {
        let t = a.today, w = a.words
        updated = a.now; day = t.n; isExample = example; numbers = a.records.settings.showNumbers
        switch a.recovery(t) {
        case .ready(let r): recovery = r.score; usualLow = r.usualLow; usualHigh = r.usualHigh; title = w.recoveryTitle(r); short = w.recoveryShort(r); why = w.recoveryWhy(r)
        case .learning(let n, let k): title = "Getting to know you"; short = "Night \(n) of \(k)"; why = "Recovery starts after \(k) nights."
        case .onBreak: title = "You're on a break"; short = "On a break"; why = "Nothing to keep up with."
        case .notSuited: title = "One day at a time"; short = "No score"; why = "Recovery is off during pregnancy."
        case .noNight: title = "No sleep recorded"; short = "No night yet"; why = "Wear your watch to bed to see this."
        }
        if let n = a.sleep[t] {
            sleep = n.asleep; asleepAt = w.time(n.main.start); upAt = w.time(n.main.end)
            if let u = a.usualSleep(before: t) { sleepWord = u.contains(n.asleep) ? "As long as usual" : n.asleep < u.low ? "Shorter than usual" : "Longer than usual" }
            let all = n.main.end.timeIntervalSince(n.main.start)
            night = n.main.pieces.map { .init(stage: $0.stage.rawValue, from: $0.start.timeIntervalSince(n.main.start) / all, to: $0.end.timeIntervalSince(n.main.start) / all) }
        }
        if let v = a.data[.restingHeart, t] ?? a.data[.restingHeart, t - 1] { rest = Int(v.rounded()); if let u = a.baseline.usual(.restingHeart, before: t) { restLow = Int(u.low.rounded()); restHigh = Int(u.high.rounded()) } }
        if let e = a.energy(t) { energy = e.points.enumerated().filter { $0.offset % 2 == 0 }.map { .init(minute: $0.element.minute, value: $0.element.value) }; energyTitle = w.energyTitle(e) }
        if a.sleep.recent(28, upTo: t).count >= 5 {
            let wake = a.records.profile.wakeAt ?? Int((a.sleep.rhythm(upTo: t)?.up ?? 1125) - 720)
            bedtime = w.pastNoon((a.sleep.tonight(need: a.need.minutes, short: a.sleep.short(a.need.minutes, upTo: t).minutes, wake: wake, d: t).lightsOut / 5).rounded() * 5)
        }
        week = (0..<7).map { i in let d = t.weekStart + i; return d <= t ? a.activeMinutes(d) : 0 }
        habits = Dictionary(uniqueKeysWithValues: a.records.habits.filter { $0.on && $0.from == nil }.prefix(6).map { ($0.id, $0.name) })
    }
}

/// What the watch sends back to the phone.
nonisolated struct WatchNote: Codable, Sendable { var day: Int, feeling: Int?, energy: Int?, habits: [String: Bool] }
