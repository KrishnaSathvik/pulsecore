import AppIntents
import PulseEngine

/// What Siri and the Shortcuts app can do. The answers are the same words the app shows.
nonisolated struct RecoveryIntent: AppIntent {
    static let title: LocalizedStringResource = "Check recovery"
    static let description = IntentDescription("Says how rested you are today.")
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let g = Glance.load(), g.isToday() else { return .result(dialog: "Open PulseCore once today, then ask again.") }
        return .result(dialog: "\(g.title). \(g.why)")
    }
}
nonisolated struct SleepIntent: AppIntent {
    static let title: LocalizedStringResource = "Check sleep"
    static let description = IntentDescription("Says how long you slept last night.")
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let g = Glance.load(), g.isToday(), let s = g.sleep else { return .result(dialog: "There is no sleep from last night yet.") }
        return .result(dialog: "You slept \(Words(calendar: .current).longHM(s)). \(g.sleepWord ?? "")")
    }
}
nonisolated struct CheckInIntent: AppIntent {
    static let title: LocalizedStringResource = "Open check-in"
    static let description = IntentDescription("Opens today's check-in.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        if let m = Shared_.model { await m.open(); if m.phase == .ready { m.go(.today); m.sheet = .checkIn(m.today) } }
        return .result()
    }
}
nonisolated struct PulseShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: RecoveryIntent(), phrases: ["How rested am I in \(.applicationName)", "Check my recovery in \(.applicationName)"], shortTitle: "Recovery", systemImageName: "leaf.fill")
        AppShortcut(intent: SleepIntent(), phrases: ["How did I sleep in \(.applicationName)"], shortTitle: "Sleep", systemImageName: "moon.stars.fill")
        AppShortcut(intent: CheckInIntent(), phrases: ["Check in with \(.applicationName)"], shortTitle: "Check in", systemImageName: "square.and.pencil")
    }
}
