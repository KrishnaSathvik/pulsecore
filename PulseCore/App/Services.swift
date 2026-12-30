import SwiftUI
import PulseEngine
import UserNotifications
import LocalAuthentication
import WatchConnectivity

// MARK: Reminders

/// Only what the person switched on. The words never say anything about their health, because other people can see a Lock Screen.
enum Reminder {
    static func allow() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false }
    static func plan(_ m: AppModel) {
        let c = UNUserNotificationCenter.current(), r = m.records.settings.reminders
        c.removeAllPendingNotificationRequests()
        guard !m.isExample, m.records.onBreak(m.today) == nil else { return }
        func add(_ id: String, _ title: String, _ body: String, _ minute: Int, weekday: Int? = nil) {
            let n = ((minute % 1440) + 1440) % 1440
            // Quiet hours win over everything except medicines and bedtime, which only make sense at their own time.
            if !id.hasPrefix("medicine"), id != "bedtime", quiet(n, r) { return }
            let x = UNMutableNotificationContent(); x.title = title; x.body = body; x.sound = .default
            var d = DateComponents(hour: n / 60, minute: n % 60); d.weekday = weekday
            c.add(.init(identifier: id, content: x, trigger: UNCalendarNotificationTrigger(dateMatching: d, repeats: true)))
        }
        if r.morning { add("morning", "Good morning", "Last night is ready to look at.", r.morningAt) }
        if r.checkIn { add("checkin", "How was today?", "A short check-in, only if you feel like it.", r.checkInAt) }
        if r.week { add("week", "Your week", "A look back at the last seven days is ready.", 10 * 60, weekday: 1) }
        if r.bedtime, let b = bedtime(m) { add("bedtime", "Time to wind down", "Lights out in about 45 minutes.", b - 45) }
        if r.medicines { for x in m.records.medicines where x.to == nil { for t in x.times { add("medicine-\(x.id)-\(t)", "A reminder from you", "Open PulseCore to mark it.", t) } } }
    }
    static func quiet(_ n: Int, _ r: Reminders) -> Bool { r.quietFrom <= r.quietTo ? n >= r.quietFrom && n < r.quietTo : n >= r.quietFrom || n < r.quietTo }
    static func bedtime(_ m: AppModel) -> Int? {
        guard m.a.sleep.recent(28, upTo: m.today).count >= 5 else { return nil }
        let t = m.a.sleep.tonight(need: m.a.need.minutes, short: m.a.sleep.short(m.a.need.minutes, upTo: m.today).minutes, wake: m.wakeAt, d: m.today)
        return Int((t.lightsOut - 720).rounded())
    }
    static func removeAll() { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }
    /// Sent at most once a day, and only when a clear change was found.
    static func unusual(_ m: AppModel) {
        guard m.records.settings.reminders.unusual, !m.isExample, m.a.unusual(m.today) != nil, UserDefaults.standard.integer(forKey: "toldUnusual") != m.today.n, !quiet(m.calendar.minuteOfDay(m.now), m.records.settings.reminders) else { return }
        UserDefaults.standard.set(m.today.n, forKey: "toldUnusual")
        let x = UNMutableNotificationContent(); x.title = "Something is different today"; x.body = "Open PulseCore to see what."
        UNUserNotificationCenter.current().add(.init(identifier: "unusual", content: x, trigger: nil))
    }
}
extension AppModel { var wakeAt: Int { records.profile.wakeAt ?? Int((a.sleep.rhythm(upTo: today)?.up ?? 1125) - 720) } }

// MARK: Lock

enum Lock {
    static var kind: String { let c = LAContext(); _ = c.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil); return c.biometryType == .faceID ? "Face ID" : c.biometryType == .touchID ? "Touch ID" : "your passcode" }
    static func open() async -> Bool {
        let c = LAContext()
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return true }
        return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Open PulseCore")) ?? false
    }
}

// MARK: Watch

/// Sends today's results to the watch and takes check-ins back.
final class WatchLink: NSObject, WCSessionDelegate {
    private weak var app: AppModel?
    init(_ app: AppModel) { self.app = app; super.init() }
    func start() { guard WCSession.isSupported(), WCSession.default.activationState == .notActivated else { return }; WCSession.default.delegate = self; WCSession.default.activate() }
    func send(_ g: Glance) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, let d = try? JSONEncoder().encode(g) else { return }
        try? WCSession.default.updateApplicationContext(["glance": d])
    }
    func clear() { if WCSession.isSupported(), WCSession.default.activationState == .activated { try? WCSession.default.updateApplicationContext(["glance": Data()]) } }
    nonisolated func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { let p = s.isPaired; Task { @MainActor in if let a = self.app { a.watchPaired = p; if a.phase == .ready { self.send(Glance(a.a, example: a.isExample)) } } } }
    nonisolated func sessionWatchStateDidChange(_ s: WCSession) { let p = s.isPaired; Task { @MainActor in self.app?.watchPaired = p } }
    nonisolated func sessionDidBecomeInactive(_ s: WCSession) {}
    nonisolated func sessionDidDeactivate(_ s: WCSession) { WCSession.default.activate() }
    nonisolated func session(_ s: WCSession, didReceiveUserInfo info: [String: Any] = [:]) {
        guard let d = info["note"] as? Data, let n = try? JSONDecoder().decode(WatchNote.self, from: d) else { return }
        Task { @MainActor in self.took(n) }
    }
    private func took(_ n: WatchNote) {
        guard let app, !app.isExample else { return }
        app.change { r in
            var c = r.checkIns[Day(n.day)] ?? CheckIn()
            if let f = n.feeling.flatMap(Feeling.init) { c.feeling = f }
            if let e = n.energy { c.energy = e }
            for (k, v) in n.habits { c.habits[k] = v ? .yes : .no }
            c.at = app.now; r.checkIns[Day(n.day)] = c
        }
    }
}
