import XCTest
@testable import PulseEngine

final class DayTests: XCTestCase {
    func testRoundTripAndWeekdays() {
        XCTAssertEqual(Day(year: 1970, month: 1, day: 1).n, 0)
        XCTAssertEqual(Day(year: 2026, month: 12, day: 30).weekday, 3) // Wednesday
        XCTAssertEqual(Day(year: 2028, month: 2, day: 29).description, "2028-02-29")
        for n in stride(from: -40_000, to: 60_000, by: 37) { let c = Day(n).ymd; XCTAssertEqual(Day(year: c.year, month: c.month, day: c.day).n, n) }
        XCTAssertEqual(Day(iso: "2026-03-08")?.weekStart.description, "2026-03-02")
        XCTAssertNil(Day(iso: "2026-13-01"))
    }
    func testClockChangeDoesNotLoseADay() {
        let d = Day(year: 2026, month: 3, day: 8) // clocks go forward in Chicago
        XCTAssertEqual(Day(d.date(utc, hour: 23, minute: 59), utc), d)
        XCTAssertEqual(Day((d + 1).date(utc), utc), d + 1)
    }
}

final class StatsTests: XCTestCase {
    func testBasics() {
        XCTAssertEqual(Stats.median([3, 1, 2]), 2); XCTAssertEqual(Stats.median([4, 1, 2, 3]), 2.5)
        XCTAssertEqual(Stats.sd([2, 4, 4, 4, 5, 5, 7, 9]), 2.13809, accuracy: 1e-5)
        XCTAssertEqual(Stats.mad([1, 1, 2, 2, 4, 6, 9]), 1.4826, accuracy: 1e-9) // median 2, deviations median 1
        XCTAssertEqual(Stats.quantile([0, 10], 0.25), 2.5)
        XCTAssertEqual(Stats.clockMean([1430, 10]), 0, accuracy: 1e-6)
        XCTAssertEqual(Stats.slope([1, 2, 3, 4], [2, 4, 6, 80]), 2 , accuracy: 24.1)
        XCTAssertEqual(Stats.rankCorrelation([1, 2, 3, 4], [1, 8, 27, 64]), 1, accuracy: 1e-12)
        XCTAssertEqual(Stats.movingAverage([10, 0], days: 7), [10, 7.5]) // weight 2 / 8
    }
    func testCorrectedMatchesPublishedExample() {
        // Benjamini and Hochberg 1995, 15 tests: at 5% the first four are kept.
        let p = [0.0001, 0.0004, 0.0019, 0.0095, 0.0201, 0.0278, 0.0298, 0.0344, 0.0459, 0.3240, 0.4262, 0.5719, 0.6528, 0.7590, 1]
        XCTAssertEqual(Stats.corrected(p).filter { $0 <= 0.05 }.count, 4)
    }
    func testChance() {
        var r = Seeded(1)
        let same = (0..<200).map { _ in Stats.chance((0..<12).map { _ in r.normal() }, (0..<12).map { _ in r.normal() }, rounds: 200, seed: r.next()) }
        // With no real difference, about 1 in 10 results falls under 0.1.
        XCTAssertEqual(Double(same.filter { $0 < 0.1 }.count) / 200, 0.1, accuracy: 0.07)
        XCTAssertLessThan(Stats.chance((0..<12).map { 5 + Double($0 % 3) }, (0..<12).map { Double($0 % 3) }), 0.002)
        XCTAssertEqual(Stats.chance([1], [2, 3]), 1)
    }
}

final class VariationTests: XCTestCase {
    func testAgainstHandWorkedValues() throws {
        // 800, 850, 800, 850 ...: every step is 50, spread is 25.
        let v = try XCTUnwrap(Variation(gaps: (0..<40).map { $0 % 2 == 0 ? 800 : 850 }))
        XCTAssertEqual(v.meanGap, 825); XCTAssertEqual(v.rmssd, 50, accuracy: 1e-9); XCTAssertEqual(v.pnn50, 0)
        XCTAssertEqual(v.sdnn, 25.3185, accuracy: 1e-3); XCTAssertEqual(v.lnRmssd, log(50), accuracy: 1e-9)
        XCTAssertEqual(v.sd1, 50 / 2.0.squareRoot(), accuracy: 0.5)
    }
    func testMissedBeatIsLeftOut() throws {
        var g = (0..<40).map { 1000 + 20 * sin(Double($0)) }; g[20] = 2005; g[30] = 480
        let v = try XCTUnwrap(Variation(gaps: g))
        XCTAssertEqual(v.dropped, 2); XCTAssertLessThan(v.rmssd, 30)
        XCTAssertNil(Variation(gaps: Array(repeating: 900, count: 10)))
        XCTAssertNil(Variation(gaps: []))
    }
}

final class SleepTests: XCTestCase {
    let d = Day(year: 2026, month: 5, day: 12)
    func raw(_ k: RawSleep.Kind, _ from: Int, _ to: Int, _ s: String = "Watch") -> RawSleep { let z = d.date(utc); return .init(k, z.addingTimeInterval(Double(from) * 60), z.addingTimeInterval(Double(to) * 60), source: s) }
    func testTwoDevicesAreNotAddedTogether() {
        let s = SleepBuilder.sessions([raw(.asleep, -60, 400, "Phone app"), raw(.light, -30, 100), raw(.deep, 100, 160), raw(.awake, 160, 170), raw(.rem, 170, 380), raw(.inBed, -50, 390, "iPhone")])
        XCTAssertEqual(s.count, 1); XCTAssertEqual(s[0].source, "Watch"); XCTAssertEqual(s[0].asleep, 400); XCTAssertEqual(s[0].awake, 10); XCTAssertEqual(s[0].toFallAsleep, 20)
    }
    func testOverlapInsideOneSourceIsCut() {
        let s = SleepBuilder.sessions([raw(.light, 0, 100), raw(.light, 50, 150)])
        XCTAssertEqual(s[0].asleep, 150)
    }
    func testNapAndNightShift() {
        let b = SleepBook(SleepBuilder.sessions([raw(.light, -40, 380), raw(.light, 14 * 60, 14 * 60 + 25)]), utc)
        XCTAssertEqual(b[d]?.naps.count, 1); XCTAssertEqual(b[d]?.asleep, 420)
        let day = SleepBook(SleepBuilder.sessions([raw(.light, 9 * 60, 16 * 60)]), utc) // sleeps after a night shift
        XCTAssertEqual(day[d]?.asleep, 420); XCTAssertTrue(day[d]!.naps.isEmpty)
    }
    func testRegularity() throws {
        func book(_ shift: (Int) -> Double) -> SleepBook {
            SleepBook((0..<30).map { i in let a = (d - i).date(utc).addingTimeInterval(shift(i) * 60); return SleepSession(pieces: [.init(.light, a, a.addingTimeInterval(8 * 3600))]) }, utc)
        }
        XCTAssertEqual(try XCTUnwrap(book { _ in 0 }.regularity(upTo: d)), 100, accuracy: 0.01)
        // Every other night 2 hours later: 4 of 24 hours differ, so 100 - 200 x 4/24.
        XCTAssertEqual(try XCTUnwrap(book { $0 % 2 == 0 ? 0 : 120 }.regularity(upTo: d)), 66.7, accuracy: 0.5)
        XCTAssertNil(SleepBook([], utc).regularity(upTo: d))
    }
    func testBedtime() {
        let t = SleepBook([], utc).tonight(need: 450, short: 0, wake: 7 * 60, d: d)
        XCTAssertEqual(t.asleep, 7 * 60 + 720 - 450 - 20); XCTAssertEqual(t.lightsOut, t.asleep - 15)
        XCTAssertEqual(SleepBook([], utc).tonight(need: 450, short: 900, wake: 420, d: d).asleep, t.asleep - 30) // never more than half an hour earlier
    }
}

final class TrainingTests: XCTestCase {
    func testTopHeartAndLevels() {
        var p = Profile(); p.birthYear = 1986
        let h = HeartLimits(profile: p, rest: 60, seen: nil, today: Day(year: 2026, month: 6, day: 1))
        XCTAssertEqual(h.top, 180) // 208 - 0.7 x 40
        XCTAssertEqual(h.effort(131), .easy); XCTAssertEqual(h.effort(132), .steady); XCTAssertEqual(h.effort(150), .hard); XCTAssertEqual(h.effort(168), .veryHard)
        XCTAssertEqual(HeartLimits(profile: p, rest: 60, seen: 191, today: Day(year: 2026, month: 6, day: 1)).top, 191)
    }
    /// The colored bars of a workout and the minutes under them must agree, whatever was recorded.
    private func agree(_ w: Workout, _ l: HeartLimits, _ name: String) {
        guard let e = Training.effort(w, l), w.heart.contains(where: { $0 > 0 }) else { return }
        let b = Training.bars(w.heart, l).compactMap { $0 }, all = e.reduce(0, +)
        XCTAssertEqual(all, w.minutes, accuracy: 1e-6, name)
        for k in Effort.allCases { XCTAssertEqual(Double(b.filter { $0.effort == k }.count), e[k.rawValue] / all * Double(b.count), accuracy: 2, "\(name), \(k.name): \(b.count) bars, \(e)") }
    }
    func testBarsAgreeWithMinutes() {
        let a = ExampleTests.a
        for w in a.data.workouts { agree(w, a.limits, "\(w.activity)") }
        for k in Example.Kind.allCases { let (d, r) = Example.make(now: a.now, calendar: a.calendar, kind: k), x = Analysis(data: d, records: r, calendar: a.calendar, now: a.now); for w in x.workouts(from: x.today - 6, to: x.today) { agree(w, x.limits, "\(k) \(w.activity)") } }
        // Recorded in the app, a point every 5 seconds: short bursts, a slow climb, holes, and an old stored split that says something else.
        let l = HeartLimits(rest: 60, top: 180)
        let made: [(String, @Sendable (Int) -> Double)] = [
            ("bursts", { i in i / 6 % 2 == 0 ? 110 : 172 }), ("fast bursts", { i in i % 3 == 0 ? 175 : 120 }), ("climb", { i in 90 + Double(i) * 0.12 }),
            ("holes", { i in if i / 40 % 3 == 1 { return 0 }; let x = Double(i) / 9; return 130 + 30 * sin(x) }), ("on the edge", { i in i % 2 == 0 ? 149 : 151 })]
        for (n, f) in made {
            for c in [40, 371, 740, 2160] { agree(Workout(activity: .run, start: a.now, minutes: Double(c) / 12, step: 5, heart: (0..<c).map(f), effort: [Double(c) / 12, 0, 0, 0]), l, "\(n) \(c)") }
        }
    }
    func testExampleWeekHasItsMinutes() {
        let a = ExampleTests.a, e = a.workouts(from: a.today - 6, to: a.today).filter { $0.name != nil }.map { a.effort($0)!.map { $0.rounded() } }
        XCTAssertTrue(e.contains([9, 19, 3, 0]), "\(e)"); XCTAssertTrue(e.contains([22, 34, 6, 0]), "\(e)"); XCTAssertTrue(e.contains([14, 8, 10, 6]), "\(e)"); XCTAssertTrue(e.contains([20, 19, 6, 0]), "\(e)")
    }
    func testKeptWorkoutGoesOn() throws {
        let s = Date(timeIntervalSince1970: 1_800_000_000)
        var k = KeptWorkout(activity: .run, start: s); k.heart = Array(repeating: 140, count: 120); k.km = 1.9; k.kcal = 101; k.last = s.addingTimeInterval(600)
        k = try JSONDecoder().decode(KeptWorkout.self, from: JSONEncoder().encode(k))
        // Closed after 10 minutes, back 5 minutes later: the clock never stopped, and the hole is 5 minutes long.
        var a = k; a.goOn(at: s.addingTimeInterval(900))
        XCTAssertEqual(a.elapsed(s.addingTimeInterval(900)), 900); XCTAssertEqual(a.heart.count, 180); XCTAssertEqual(a.heart.suffix(60), ArraySlice(Array(repeating: 0, count: 60)))
        // Health counted 13 minutes, because of a pause nobody here saw.
        var b = k; b.goOn(at: s.addingTimeInterval(900), counted: 780, paused: false)
        XCTAssertEqual(b.elapsed(s.addingTimeInterval(960)), 840, accuracy: 1e-6); XCTAssertEqual(b.heart.count, 156)
        // Paused when it closed: still paused, and the time stands still.
        var c = k; c.pausedAt = s.addingTimeInterval(590); c.goOn(at: s.addingTimeInterval(4000))
        XCTAssertEqual(c.elapsed(s.addingTimeInterval(9000)), 590); XCTAssertEqual(c.heart.count, 120)
        c.goOn(at: s.addingTimeInterval(4000), counted: 590, paused: true); XCTAssertEqual(c.elapsed(s.addingTimeInterval(9000)), 590, accuracy: 1e-6)
        // It can't go on: what was recorded is kept, up to the last note.
        let w = k.workout(source: "PulseCore")
        XCTAssertEqual(w.minutes, 10); XCTAssertEqual(w.end, k.last); XCTAssertEqual(w.km, 1.9); XCTAssertEqual(w.kcal, 101); XCTAssertEqual(w.heart.count, 120)
    }
    func testKeptLifts() {
        let s = Date(timeIntervalSince1970: 1_800_000_000), k = KeptLifts(session: .init(start: s, minutes: 0, entries: []), last: s.addingTimeInterval(1800), example: false)
        XCTAssertEqual(k.minutes(finished: s.addingTimeInterval(2400)), 40); XCTAssertEqual(k.minutes(finished: s.addingTimeInterval(90_000)), 30)
    }
    func testImpulse() throws {
        let h = HeartLimits(rest: 60, top: 180), w = Workout(activity: .run, start: .now, minutes: 30, heart: Array(repeating: 120, count: 30))
        XCTAssertEqual(try XCTUnwrap(Training.impulse(w, h, .male)), 30 * 0.5 * 0.64 * exp(0.96), accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Training.impulse(w, h, .female)), 30 * 0.5 * 0.86 * exp(0.835), accuracy: 1e-9)
        XCTAssertNil(Training.impulse(Workout(activity: .strength, start: .now, minutes: 30), h, .male))
    }
    func testSplitsAddUp() {
        let w = Workout(activity: .run, start: .now, minutes: 31, km: 31 / 6.0, step: 60, heart: Array(repeating: 140, count: 31), pace: Array(repeating: 6, count: 31))
        let s = Training.splits(w, unitKm: 1)
        XCTAssertEqual(s.count, 6); XCTAssertEqual(s[0].minutes, 6, accuracy: 1e-6); XCTAssertEqual(s[5].part, 1 / 6.0, accuracy: 1e-6)
        XCTAssertEqual(s.reduce(0) { $0 + $1.minutes * $1.part }, 31, accuracy: 1e-6)
    }
    func testStrength() {
        XCTAssertEqual(Strength.best(100, 1), 100); XCTAssertEqual(try XCTUnwrap(Strength.best(90, 10)), 120, accuracy: 1e-9)
        XCTAssertNil(Strength.best(50, 15)); XCTAssertNil(Strength.best(0, 8))
    }
    func testRestingEnergy() { XCTAssertEqual(BodyMath.resting(kg: 80, cm: 180, age: 40, sex: .male), 1730); XCTAssertEqual(BodyMath.resting(kg: 60, cm: 165, age: 30, sex: .female), 1320.25) }
}

final class LabTests: XCTestCase {
    let report = """
    Quest Diagnostics
    Patient: SAMPLE, PERSON   DOB: 01/02/1990
    Collected: 11/12/2026 08:10
    CHOLESTEROL, TOTAL    186    <200 mg/dL
    HDL CHOLESTEROL    60    > OR = 50 mg/dL
    LDL-CHOLESTEROL    108 H    <100 mg/dL (calc)
    TRIGLYCERIDES    92    <150 mg/dL
    HEMOGLOBIN A1c    5.3    <5.7 %
    VITAMIN D, 25-HYDROXY    41    30-100 ng/mL
    VITAMIN B12    480    200-1100 pg/mL
    TSH    1.90    0.40-4.50 mIU/L
    WHITE BLOOD CELL COUNT    6.1    3.8-10.8 Thousand/uL
    CREATININE    0.82    0.50-0.97 mg/dL
    HS-CRP    <0.3    mg/L
    Glucose
    88 mg/dL 65-99
    Page 1 of 2
    """
    func testReadsAReport() throws {
        let r = LabReader.read(report)
        XCTAssertEqual(r.day, Day(year: 2026, month: 11, day: 12)); XCTAssertEqual(r.lab, "Quest Diagnostics")
        let v = Dictionary(uniqueKeysWithValues: r.found.map { ($0.value.marker, $0.value) })
        XCTAssertEqual(Set(v.keys), ["chol", "hdl", "ldl", "trig", "a1c", "vitd", "b12", "tsh", "wbc", "creat", "crp", "glucose"])
        XCTAssertEqual(v["chol"]?.value, 186); XCTAssertEqual(v["chol"]?.high, 200); XCTAssertNil(v["chol"]?.low)
        XCTAssertEqual(v["hdl"]?.low, 50); XCTAssertEqual(v["ldl"]?.place, .above)
        XCTAssertEqual(v["vitd"]?.value, 41); XCTAssertEqual(v["vitd"]?.low, 30); XCTAssertEqual(v["vitd"]?.high, 100); XCTAssertEqual(v["b12"]?.value, 480)
        XCTAssertEqual(v["crp"]?.sign, "<"); XCTAssertEqual(v["glucose"]?.value, 88); XCTAssertEqual(v["wbc"]?.unit, "Thousand/uL")
    }
    func testUnits() throws {
        XCTAssertEqual(try XCTUnwrap(Marker.byID["chol"]?.normal(5, "mmol/L")), 193.35, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(Marker.byID["glucose"]?.normal(5, "mmol/L")), 90.08, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(Marker.byID["a1c"]?.normal(42, "mmol/mol")), 6.0, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(Marker.byID["wbc"]?.normal(6, "K/uL")), 6)
        XCTAssertNil(Marker.byID["lpa"]?.normal(30, "mg/dL")) // can't be converted honestly
    }
    func testNothingIsInvented() { XCTAssertTrue(LabReader.read("Hello\nInvoice total 186 USD\nPage 3").found.isEmpty) }
    func testEveryAliasLeadsHome() { for m in Marker.all { for a in m.aliases { XCTAssertEqual(Marker.find(a)?.id, m.id, a) } } }
}

final class CycleTests: XCTestCase {
    func testPrediction() throws {
        let s = Day(year: 2026, month: 1, day: 5); var f: [Day: Flow] = [:]
        for k in 0..<6 { for i in 0..<5 { f[s + k * 28 + i] = i == 4 ? .spotting : .medium } }
        let b = CycleBook(health: f, own: .init())
        XCTAssertEqual(b.periods.count, 6); XCTAssertEqual(b.periods[0].length, 4); XCTAssertEqual(b.usualLength, 28)
        let today = s + 5 * 28 + 10, n = try XCTUnwrap(b.next(after: today))
        XCTAssertEqual(n.likely, s + 6 * 28); XCTAssertEqual(b.dayOfCycle(today), 11); XCTAssertEqual(b.phase(today), .before); XCTAssertEqual(b.phase(today + 10), .after)
        XCTAssertNil(CycleBook(health: [:], own: .init()).next(after: today))
        var own = CycleInfo(); own.hormonalBirthControl = true
        XCTAssertNil(CycleBook(health: f, own: own).phase(today))
    }
    func testPregnancyWeeks() { let p = Pregnancy(due: Day(280)); XCTAssertEqual(p.along(Day(0))?.weeks, 0); XCTAssertEqual(p.along(Day(150))?.weeks, 21); XCTAssertEqual(p.along(Day(150))?.days, 3) }
}

final class HonestyTests: XCTestCase {
    func testNewPersonGetsNoScore() {
        let m = Example.make(now: morning, calendar: utc, kind: .newcomer), a = Analysis(data: m.0, records: m.1, calendar: utc, now: morning)
        guard case .learning(let n, let need) = a.recovery(a.today) else { return XCTFail() }
        XCTAssertEqual(n, 5); XCTAssertEqual(need, 14); XCTAssertNil(a.unusual(a.today)); XCTAssertTrue(a.patterns().allSatisfy { $0.sure == .tooEarly }); XCTAssertFalse(a.stress.ready)
    }
    func testEmptyDataNeverCrashesOrInvents() {
        let a = Analysis(data: Dataset(), records: Records(), calendar: utc, now: morning)
        XCTAssertNil(a.recovery(a.today).value); XCTAssertNil(a.energy(a.today)); XCTAssertTrue(a.patterns().isEmpty); XCTAssertTrue(a.lookBack(.month).isEmpty); XCTAssertNil(a.loadBalance)
        XCTAssertTrue(a.ring.allSatisfy { $0.kind == .off })
        for q in Analysis.starterQuestions where !q.contains("mean") { XCTAssertTrue(["Not enough yet to say", "No clear pattern yet"].contains(a.ask(q).title), q + a.ask(q).title) }
        XCTAssertTrue(Export.csv(a).isEmpty)
    }
    func testUnusualNight() throws {
        let m = Example.make(now: morning, calendar: utc, kind: .unusual), a = Analysis(data: m.0, records: m.1, calendar: utc, now: morning), u = try XCTUnwrap(a.unusual(a.today))
        XCTAssertEqual(u.kind, .several); XCTAssertGreaterThanOrEqual(u.signs.count, 3); XCTAssertEqual(a.recovery(a.today).value?.word, .low)
    }
    func testPregnancyAndBreakHaveNoScore() {
        let m = Example.make(now: morning, calendar: utc, kind: .pregnant), a = Analysis(data: m.0, records: m.1, calendar: utc, now: morning)
        XCTAssertEqual(a.recovery(a.today), .notSuited)
        var r = ExampleTests.made.1; r.breaks = [.init(reason: .vacation, from: a.today - 1, to: a.today + 3)]
        let b = Analysis(data: ExampleTests.made.0, records: r, calendar: utc, now: morning)
        if case .onBreak = b.recovery(b.today) {} else { XCTFail() }
        XCTAssertNil(b.unusual(b.today))
    }
    func testMissingAnswerIsNotNo() {
        var r = Records(); r.checkIns[Day(100)] = CheckIn()
        let f = PatternFinder(data: Dataset(), records: r, sleep: SleepBook([], utc), recovery: [:], stress: [:])
        XCTAssertNil(f.did(r.habits.first { $0.id == "alcohol" }!, Day(100)))
        r.checkIns[Day(100)]!.habits["alcohol"] = .no
        XCTAssertEqual(PatternFinder(data: Dataset(), records: r, sleep: SleepBook([], utc), recovery: [:], stress: [:]).did(r.habits.first { $0.id == "alcohol" }!, Day(100))?.yes, false)
    }
    func testNoiseGivesNoPatterns() {
        // 90 days of pure noise with five habits: nothing should be called "very sure", and hardly anything "fairly sure".
        var r = Seeded(99), said = 0
        for round in 0..<20 {
            var rec = Records(), d = Dataset()
            for i in 0..<90 { let k = Day(20_000 + i); var c = CheckIn(); for h in ["coffeeLate", "alcohol", "mealLate", "screens", "sunlight"] { c.habits[h] = r.unit() < 0.5 ? .yes : .no }; c.energy = 1 + Int(r.unit() * 5); c.mood = 1 + Int(r.unit() * 5); rec.checkIns[k] = c; d.set(.sleepingHeart, k, 55 + 3 * r.normal()); d.set(.variation, k, 50 + 8 * r.normal()) }
            let p = PatternFinder(data: d, records: rec, sleep: SleepBook([], utc), recovery: [:], stress: [:]).all(upTo: Day(20_090))
            XCTAssertFalse(p.contains { $0.sure == .very }, "round \(round)"); said += p.filter { $0.sure == .fairly }.count
        }
        XCTAssertLessThanOrEqual(said, 6) // about 1 in 10 tries may be fooled; 20 tries here
    }
    func testPlanIsBalanced() { for s in 1...20 { let p = TrialMaker.plan(days: 14, seed: UInt64(s)); XCTAssertEqual(p.filter { $0 }.count, 7); for i in 3..<14 { XCTAssertFalse(p[i] == p[i - 1] && p[i] == p[i - 2] && p[i] == p[i - 3]) } } }
    func testRewordingCannotAddNumbers() {
        let a = ExampleTests.a.ask("How did I sleep?")
        XCTAssertTrue(a.accepts("You slept 7h 12m, right in your usual range.")); XCTAssertFalse(a.accepts("You slept 8h 12m.")); XCTAssertFalse(a.accepts("You may have a sleep disorder.")); XCTAssertFalse(a.accepts(""))
    }
    func testRecordsSurviveSaving() throws {
        let r = ExampleTests.made.1, d = ExampleTests.made.0
        XCTAssertEqual(try Export.decoder().decode(Records.self, from: Export.encoder().encode(r)).labs, r.labs)
        let x = try JSONDecoder().decode(Dataset.self, from: JSONEncoder().encode(d)); XCTAssertEqual(x.sleep, d.sleep); XCTAssertEqual(x.days.count, d.days.count)
    }
    func testAWorkoutSavedToHealthCountsOnce() {
        let cal = ExampleTests.a.calendar, now = ExampleTests.a.now, w = Workout(activity: .walk, start: now.addingTimeInterval(-7200), minutes: 30)
        var d = Dataset(), r = Records(); d.workouts = [w]; r.addedWorkouts = [w, .init(activity: .yoga, start: now.addingTimeInterval(-90_000), minutes: 20)]
        XCTAssertEqual(Analysis(data: d, records: r, calendar: cal, now: now).data.workouts.count, 2)
    }
    func testSpreadsheetFormulaIsNotRun() { XCTAssertEqual(Export.cell("=SUM(A1)"), "'=SUM(A1)"); XCTAssertEqual(Export.cell("a,b"), "\"a,b\"") }
    func testNoJargon() {
        let a = ExampleTests.a; var said = Analysis.starterQuestions.flatMap { q in let r = a.ask(q); return [r.title, r.basis] + r.lines }
        said += a.patterns().map { a.words.patternTitle($0, a.habit($0.habit)) } + Span.allCases.map { a.lookBackTitle(a.lookBack($0), $0) }
        for s in said { for w in ["SDNN", "RMSSD", "HRV", "VO", "baseline", "z-score", "p-value", "correlat", "significan", "circadian", "TRIMP", "parasymp", "physiolog", "metric", "algorithm"] { XCTAssertFalse(s.contains(w), "\(w): \(s)") } }
    }
}
