import XCTest
@testable import PulseEngine

/// What a newcomer meets first: the right first day for each kind of person, and words anyone knows.
final class NewcomerTests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!; return c }
    private var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 7, minute: 24))! }
    private func look(_ d: Dataset, _ r: Records = Records()) -> Analysis { Analysis(data: d, records: r, calendar: cal, now: now) }

    func testEachKindOfPersonGetsTheRightFirstDay() {
        let (full, _) = Example.make(now: now, calendar: cal), (few, _) = Example.make(now: now, calendar: cal, kind: .newcomer)
        XCTAssertEqual(look(full).has(nothingFromHealth: false, watchPaired: true), .ready)
        guard case .nights(let n) = look(few).has(nothingFromHealth: false, watchPaired: true) else { return XCTFail("a few nights") }
        XCTAssertTrue((1..<Usual.need).contains(n))
        // An iPhone alone: steps and nothing else.
        var phone = Dataset(); let t = Day(now, cal)
        for x in days(t - 40, t) { phone.set(.steps, x, 6_000) }
        XCTAssertEqual(look(phone).has(nothingFromHealth: false, watchPaired: false), .phone)
        XCTAssertEqual(look(phone).has(nothingFromHealth: false, watchPaired: true), .newWatch, "a paired watch that recorded nothing yet")
        var first = phone; first.set(.restingHeart, t, 60)
        XCTAssertEqual(look(first).has(nothingFromHealth: false, watchPaired: false), .newWatch, "a watch shows itself by its first heart rate")
        var old = phone; old.set(.restingHeart, t - 38, 60)
        XCTAssertEqual(look(old).has(nothingFromHealth: false, watchPaired: false), .phone, "a watch that is no longer worn")
        // Nothing shared stays "nothing", also after a workout or a lab report was typed in.
        var own = Records(); own.addedWorkouts = [.init(activity: .walk, start: now.addingTimeInterval(-7_200), minutes: 30)]
        XCTAssertEqual(look(Dataset(), own).has(nothingFromHealth: true, watchPaired: true), .nothing)
    }
    /// Five nights are too few to call a month steady.
    func testNoVerdictBeforeThereIsEnough() {
        let (few, r) = Example.make(now: now, calendar: cal, kind: .newcomer), a = look(few, r)
        for s in Span.allCases { XCTAssertFalse(a.lookBackTitle(a.lookBack(s), s).contains("steady"), s.rawValue) }
        XCTAssertEqual(a.lookBackTitle(a.lookBack(.month), .month), "Too early to compare your sleep and heart")
    }
    /// Notes saved by an earlier version have no closed hints in them and must still open.
    func testOlderNotesStillOpen() throws {
        var r = Records(); r.settings.metric = true
        var j = try XCTUnwrap(JSONSerialization.jsonObject(with: Export.encoder().encode(r)) as? [String: Any]), s = try XCTUnwrap(j["settings"] as? [String: Any])
        s["tipsSeen"] = nil; j["settings"] = s
        let back = try Export.decoder().decode(Records.self, from: JSONSerialization.data(withJSONObject: j))
        XCTAssertTrue(back.settings.metric); XCTAssertNil(back.settings.tipsSeen)
        r.settings.tipsSeen = ["today"]; XCTAssertEqual(try Export.decoder().decode(Records.self, from: Export.encoder().encode(r)).settings.tipsSeen, ["today"])
    }
    /// Every sentence the calculations can say about the made-up people, read for words nobody uses at home.
    func testNoLabWordsAnywhere() {
        let banned = [" ms", "rmssd", "sdnn", "hrv", "vo2", "kcal", "milliseconds", "thousandths", "baseline", "circadian", "chronotype", "overnight signs", "night signs", "signs are", "standard deviation", "percentile", "trimp", "acute", "chronic", "sinus", "functional training", "held you back", "follow something"]
        for k in Example.Kind.allCases {
            let (d, r) = Example.make(now: now, calendar: cal, kind: k), a = look(d, r), w = a.words, t = a.today
            var said: [String] = []
            if let x = a.recovery(t).value { said += [w.recoveryTitle(x), w.recoveryWhy(x), w.recoveryAdvice(x)] + x.parts.flatMap { [w.partName($0.kind), w.partValue($0), w.partEffect($0)] } }
            let s = a.signs(t); said += [w.signsTitle(s)] + s.flatMap { [w.signName($0.sign), w.signValue($0), w.signLong($0)] }
            if let u = a.unusual(t) { said.append(w.unusualTitle(u)) }
            if let e = a.energy(t) { said += [w.energyTitle(e), w.bestTime(e)] }
            for p in Span.allCases { let c = a.lookBack(p); said.append(a.lookBackTitle(c, p)); said += c.flatMap { [w.topicName($0.topic), w.topicValue($0.topic, $0.now), w.changeTitle($0, p), w.changeNote($0, p)] } }
            for o in Outcome.allCases { said += [w.outcomeName(o), w.outcomeUnit(o), w.outcomeValue(o, 40), w.change(o, 3), w.change(o, -3)] }
            for x in Activity.allCases { said += [w.activity(x), w.choice(x)] }
            for q in Analysis.starterQuestions + ["How is my heartbeat variation?", "Is anything unusual today?", "Is my fitness changing?", "How is my stress?", "How is my energy?", "What does recovery mean?", "What does fitness mean?", "Are my labs okay?", "How many steps?", "How is my weight?"] { let y = a.ask(q); said += [y.title, y.basis, y.goName ?? ""] + y.lines + y.next }
            for l in said { let low = " " + l.lowercased() + " "; for b in banned where low.contains(b + (b == " ms" ? " " : "")) { XCTFail("\(k): “\(l)” says “\(b.trimmingCharacters(in: .whitespaces))”") } }
        }
        XCTAssertEqual(Words(calendar: cal).choice(.other), "Other"); XCTAssertEqual(Words(calendar: cal).activity(.other), "Workout")
    }
    /// A short lab name is never left alone: each has a sentence of everyday words.
    func testEveryLabResultIsExplained() { for m in Marker.all { XCTAssertGreaterThan(m.about.split(separator: " ").count, 2, m.name); XCTAssertTrue(m.about.hasSuffix("."), m.name) } }
    /// The night on the first screen is the length the first screen says.
    func testFirstScreenNight() { XCTAssertEqual(Words(calendar: cal).hm(Example.oneNight.asleep), "7h 12m"); XCTAssertTrue(Example.oneNight.hasStages) }
    /// Numbers that mean nothing by themselves are said in words.
    func testPlaceInWords() { let w = Words(calendar: cal); XCTAssertEqual(w.place(30, 40, 60), "Lower than usual"); XCTAssertEqual(w.place(50, 40, 60), "Usual"); XCTAssertEqual(w.place(70, 40, 60), "Higher than usual") }
}
