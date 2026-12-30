import XCTest
@testable import PulseEngine

let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Chicago")!; return c }()
let morning = Day(year: 2026, month: 12, day: 30).date(utc, hour: 7, minute: 24)

final class ExampleTests: XCTestCase {
    static let made: (Dataset, Records) = Example.make(now: morning, calendar: utc)
    static let a = Analysis(data: made.0, records: made.1, calendar: utc, now: morning)

    func testShow() throws {
        let a = Self.a, w = a.words, t = a.today
        print("RECOVERY", a.recovery(t)); if let r = a.recovery(t).value { print(w.recoveryTitle(r), "|", w.recoveryWhy(r), w.recoveryAdvice(r)) }
        for i in (0..<14).reversed() { let d = t - i; print(w.shortWeekday(d), a.recoveryHistory[d].map { Int($0) } ?? -1, a.sleep[d].map { w.hm($0.asleep) } ?? "-", a.data[.restingHeart, d] ?? 0, a.data[.variation, d] ?? 0, a.unusual(d).map { w.unusualTitle($0) } ?? "") }
        let n = a.sleep[t]!; print("NIGHT", w.hm(n.asleep), w.hm(n.main.minutes(.deep)), w.hm(n.main.minutes(.rem)), w.hm(n.main.minutes(.light)), w.hm(n.main.awake), w.time(n.main.start), w.time(n.main.end), w.sleepTitle(n, usual: a.usualSleep(before: t)), a.need)
        for s in [SleepStage.deep, .rem, .light, .awake] { print(s, a.usualStage(s, before: t)!) }
        print("RHYTHM", a.sleep.rhythm(upTo: t)!, a.sleep.regularity(upTo: t) ?? -1, a.sleep.short(a.need.minutes, upTo: t))
        let e = a.energy(t)!; print("ENERGY", w.energyTitle(e), "|", w.bestTime(e)); print(e.points.map { "\($0.minute / 60):\($0.minute % 60)=\(Int($0.value))" }.joined(separator: " ")); print("dip", e.dip as Any)
        let y = a.energy(t - 1)!; print("YEST", w.bestTime(y), y.best, y.dip as Any)
        let g = a.stress.grid(upTo: t - 1); print("STRESS", w.stressTitle(g)); for k in 1...7 { print(g.filter { $0.weekday == k }.map { $0.level.map { String(format: "%.1f", $0) } ?? "--" }.joined(separator: " ")) }
        print("LOAD", a.loadBalance as Any, a.limits); let ws = a.workouts(from: t - 6, to: t); print(ws.map { "\($0.activity) \($0.minutes) \(a.effort($0)!.map { Int($0) })" })
        for p in a.patterns().prefix(12) { print("PATTERN", w.patternTitle(p, a.habit(p.habit)), p.withMiddle, p.withoutMiddle, p.withDays.count, p.withoutDays.count, String(format: "%.4f", p.corrected), p.sure, p.alsoCommon ?? "-", p.holdsAllWeek as Any) }
        for t in a.records.trials { print("TRIAL", t.habitName, TrialMaker.result(t, a.finder)) }
        for s in Span.allCases { let c = a.lookBack(s); print("BACK", s, a.lookBackTitle(c, s)); for x in c { print("   ", w.topicName(x.topic), w.topicValue(x.topic, x.now), "|", w.changeNote(x, s)) } }
        for q in Analysis.starterQuestions + ["Is my cholesterol ok?", "labs", "Is anything unusual?", "Is my fitness changing?", "chest pain", "bananas", "what is my weight"] { let r = a.ask(q); print("Q", q, "\n  ", r.title, "\n  ", r.lines.joined(separator: " "), "|", r.goName ?? "-") }
        print("CYCLE", a.cycle.recentLengths, a.cycle.next(after: t) as Any, a.cycle.phase(t) as Any, a.cycle.dayOfCycle(t) as Any)
        print("CSV", Export.csv(a).mapValues { $0.count })
        print("RING", Dictionary(grouping: a.ring, by: \.kind).mapValues(\.count))
    }
    func testUrgentWordsAreCaughtHoweverTheyAreTyped() {
        let now = DateComponents(calendar: .current, year: 2026, month: 12, day: 30, hour: 7, minute: 24).date!, (d, r) = Example.make(now: now, calendar: .current), a = Analysis(data: d, records: r, calendar: .current, now: now)
        for q in ["I can't breathe", "I can\u{2019}t breathe", "chest pain", "I want to kill myself"] { XCTAssertTrue(["Get help now", "Please talk to someone right now"].contains(a.ask(q).title), q) }
        XCTAssertEqual(a.ask("what's recovery?").title, a.ask("what\u{2019}s recovery?").title)
    }
    func testAnEveningExampleHasADayInIt() {
        let now = DateComponents(calendar: .current, year: 2026, month: 12, day: 29, hour: 20, minute: 40).date!, (d, r) = Example.make(now: now, calendar: .current), a = Analysis(data: d, records: r, calendar: .current, now: now)
        XCTAssertGreaterThan(d[.steps, a.today] ?? 0, 4000); XCTAssertTrue(d.workouts.contains { Day($0.start, .current) == a.today })
    }
    func testTheEverydayMorningIsInTheUsualRange() {
        let now = DateComponents(calendar: .current, year: 2026, month: 12, day: 30, hour: 7, minute: 24).date!, (d, r) = Example.make(now: now, calendar: .current), a = Analysis(data: d, records: r, calendar: .current, now: now)
        XCTAssertEqual(a.words.signsTitle(a.signs(a.today)), "Everything was in your usual range")
    }
}
