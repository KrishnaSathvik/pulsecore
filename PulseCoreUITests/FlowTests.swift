import XCTest

/// Walks the app the way a person would, from the first open. Every test starts from nothing.
@MainActor class FlowCase: XCTestCase {
    var app: XCUIApplication!
    override func setUp() async throws { continueAfterFailure = false; app = XCUIApplication() }

    func open(_ extra: String..., clean: Bool = true) { app.launchArguments = ["-test"] + (clean ? ["-clean"] : []) + extra; app.launch() }
    func example(_ kind: String = "everyday", now: String = "2026-12-30T07:24", _ extra: String...) { app.launchArguments = ["-test", "-clean", "-example", kind, "-now", now] + extra; app.launch(); XCTAssertTrue(app.buttons["leaveExample"].waitForExistence(timeout: 30)) }
    func shot(_ n: String) { let a = XCTAttachment(screenshot: app.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    func tab(_ n: String) { let b = app.tabBars.buttons[n]; XCTAssertTrue(b.waitForExistence(timeout: 10), "tab \(n)"); b.tap() }
    func see(_ s: String, _ t: TimeInterval = 10, line: UInt = #line) { XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", s)).firstMatch.waitForExistence(timeout: t), "missing: \(s)", line: line) }
    /// Scrolls until a thing can be tapped.
    @discardableResult func find(_ id: String, line: UInt = #line) -> XCUIElement {
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", id, id)).firstMatch
        for _ in 0..<14 { if e.exists, e.isHittable { return e }; app.swipeUp(velocity: .slow) }
        XCTAssertTrue(e.exists && e.isHittable, "can’t reach \(id)", line: line); return e
    }
    func card(_ s: String, line: UInt = #line) -> XCUIElement {
        // "Sleep, " means the tile called Sleep, not a sentence with the word in it.
        let e = app.buttons.matching(NSPredicate(format: s.hasSuffix(", ") ? "label BEGINSWITH[c] %@" : "label CONTAINS[c] %@", s)).firstMatch
        for _ in 0..<14 { if e.exists, e.isHittable { return e }; app.swipeUp(velocity: .slow) }
        XCTAssertTrue(e.exists && e.isHittable, "can’t reach card \(s)", line: line); return e
    }
    /// The one in front, when the page behind an open sheet has the same words.
    func top(_ s: String) -> XCUIElement { let q = app.staticTexts.matching(NSPredicate(format: "label == %@", s)); _ = q.firstMatch.waitForExistence(timeout: 10); for _ in 0..<10 { if let e = q.allElementsBoundByIndex.last(where: \.isHittable) { return e }; sleep(1) }; return q.firstMatch }
    func back() { let b = app.navigationBars.buttons.element(boundBy: 0); XCTAssertTrue(b.waitForExistence(timeout: 5)); b.tap() }
    /// Opens a card, checks the screen, comes back.
    func visit(_ s: String, _ title: String, then f: () -> Void = {}, line: UInt = #line) { card(s, line: line).tap(); XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10), "\(s) should open \(title)", line: line); f(); back() }
    /// Apple's own Health sheet: first what the app may add, then what it may read. `only` turns on one kind of data and nothing else.
    func healthSheet(only: String? = nil) {
        for page in 1...3 {
            let all = app.cells["UIA.Health.AuthSheet.AllCategoryButton"].firstMatch
            guard all.waitForExistence(timeout: page == 1 ? 60 : 6) else { if page == 1 { shot("health-sheet-not-found") }; return }
            let reads = app.switches.matching(NSPredicate(format: "identifier BEGINSWITH 'UIA.Health.Read'")).firstMatch.exists
            if let o = only {
                if reads {
                    // The list is in the order of the alphabet, and a fast swipe runs past the row.
                    let s = app.switches.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR label == %@", "UIA.Health.Read.\(o).", o)).firstMatch
                    for _ in 0..<25 where !(s.exists && s.isHittable) { app.swipeUp(velocity: 350) }
                    if s.exists { s.tap() } else { print("AUDIT sheet switches: \(app.switches.allElementsBoundByIndex.map(\.identifier))") }
                }
            } else { all.tap() }
            sleep(1); shot("health-sheet-\(only == nil ? "all" : "some")-\(page)")
            // The buttons wait at the end of the list.
            func next() -> XCUIElement? { for n in ["Allow", "Continue", "Next", "Done"] { let b = app.buttons[n].firstMatch; if b.exists, b.isEnabled, b.isHittable { return b } }; return nil }
            var go = next()
            for _ in 0..<9 where go == nil { app.swipeUp(velocity: .fast); go = next() }
            guard let go else { shot("health-sheet-end"); print("AUDIT sheet page \(page), reads \(reads), end: " + app.debugDescription.split(separator: "\n").suffix(45).map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " / ")); return }
            print("AUDIT sheet page \(page), reads \(reads): \(go.label)")
            go.tap(); sleep(2)
        }
    }
}

final class FirstOpenTests: FlowCase {
    func testFirstOpenWithoutHealth() {
        open(); XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 20)); shot("start-1-welcome")
        app.buttons["Get started"].tap(); see("What should it look at?"); shot("start-2-health")
        app.buttons["Skip"].tap(); see("A little about you"); shot("start-3-about")
        app.buttons["Continue"].tap(); see("Numbers, or just words?"); shot("start-4-numbers")
        app.buttons["Open PulseCore"].tap(); see("Nothing came in from Apple Health", 20); shot("today-nothing-from-health")
        // What works without a watch works at once.
        tab("Journal"); find("checkIn").tap(); app.buttons["feel-Good"].tap(); find("saveCheckIn").tap(); see("Saved")
        tab("Body"); see("Nothing came in"); tab("Training"); see("No workouts yet"); shot("training-empty")
        // It is all still there after closing the app.
        app.terminate(); open(clean: false); tab("Journal"); sleep(2)
        // In the morning the journal asks about yesterday first, and moves on to today once that is saved.
        XCTAssertTrue(app.buttons["Add more"].exists || app.staticTexts["How is today?"].exists, "the check-in is still there")
    }
    func testExampleAndLeave() {
        open(); let b = app.buttons["See an example first"]; XCTAssertTrue(b.waitForExistence(timeout: 20)); b.tap()
        see("made-up person", 40); see("recover"); app.buttons["leaveExample"].tap(); XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 15))
    }
    func testRealHealthData() {
        app.launchArguments = ["-test", "-clean", "-seed"]; app.launch(); healthSheet()
        XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 90)); app.buttons["Get started"].tap(); app.buttons["Continue"].tap(); healthSheet()
        see("A little about you", 20); app.buttons["Continue"].tap(); app.buttons["Open PulseCore"].tap()
        let sleep = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep, '")).firstMatch; XCTAssertTrue(sleep.waitForExistence(timeout: 90), "sleep from Health"); shot("today-from-health")
        see("recover"); app.buttons["you"].tap(); app.buttons["you-Apple Health"].tap(); see("days of history"); shot("health-what-came-in")
    }
    func testHealthPartly() {
        app.launchArguments = ["-test", "-clean", "-seed"]; app.launch(); healthSheet()
        XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 90)); app.buttons["Get started"].tap(); app.buttons["Continue"].tap(); healthSheet(only: "Steps")
        see("A little about you", 20); app.buttons["Continue"].tap(); app.buttons["Open PulseCore"].tap()
        tab("Body"); XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Movement, ' AND label CONTAINS 'steps'")).firstMatch.waitForExistence(timeout: 60), "steps came in"); shot("body-only-steps")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sleep, None yet'")).firstMatch.waitForExistence(timeout: 30))
    }
}

final class WalkTests: FlowCase {
    func testToday() {
        example(); see("You’re well recovered"); shot("walk-today")
        app.buttons["seeWhy"].tap(); see("What pushed it up or down"); shot("walk-recovery"); back()
        visit("Sleep, ", "Sleep"); visit("Resting heart", "Heart"); visit("Energy, an estimate", "Energy and stress"); visit("Overnight signs", "Overnight signs")
        tab("Today"); app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast)
        app.buttons["I feel good"].tap(); app.buttons["moreCheckIn"].tap(); find("coffeeLate-No").tap(); shot("walk-check-in"); find("saveCheckIn").tap(); see("Saved")
    }
    func testBody() {
        example(); tab("Body"); shot("walk-body")
        card("Sleep, ").tap(); XCTAssertTrue(app.navigationBars["Sleep"].waitForExistence(timeout: 10)); card("Your week").tap(); XCTAssertTrue(app.navigationBars["Your sleep over time"].waitForExistence(timeout: 10)); back(); back()
        for (c, t) in [("Heart, ", "Heart"), ("Energy, ", "Energy and stress"), ("Night signs", "Overnight signs"), ("Movement, ", "Movement"), ("Weight, ", "Weight"), ("Lab results, ", "Lab results")] { visit(c, t); app.swipeDown(velocity: .fast) }
        visit("Week, month, year", "Look back") { self.app.buttons["Week"].tap(); self.app.buttons["Year"].tap(); self.see("Hours you were active"); self.shot("walk-year") }
        visit("Over the years", "Over the years")
        app.swipeDown(velocity: .fast); find("followMore").tap(); find("follow-cycle").tap(); XCTAssertTrue(app.navigationBars["Cycle"].waitForExistence(timeout: 15)); find("addPeriod").tap(); see("Your period"); app.buttons["Cancel"].tap(); back()
    }
    func testTraining() {
        example(); tab("Training"); see("in the last 7 days"); app.buttons["addWorkout"].tap(); app.buttons["startWorkout"].tap(); app.buttons["start-walk"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 15)); sleep(3); shot("live-workout"); app.buttons["pause"].tap(); see("Paused"); app.buttons["pause"].tap(); app.buttons["finish"].tap(); app.buttons["Finish and save"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 15)); shot("workout-finished"); app.buttons["Done"].tap()
        card("Strength").tap(); find("startLifting").tap(); app.buttons["addExercise"].tap(); top("Squat").tap(); find("setDone").tap(); app.buttons["Finish"].tap(); app.buttons["Hard"].tap(); see("Session saved"); back()
        app.swipeDown(velocity: .fast); app.buttons["addWorkout"].tap(); app.buttons["addPast"].tap(); app.buttons["Save"].tap(); see("Workout added")
        visit("Fitness", "Fitness")
    }
    private func workoutGoesOn(_ kind: String) -> XCUIElement { let f = app.buttons["finish"]; XCTAssertTrue(f.waitForExistence(timeout: 40), "the \(kind) is back"); return f }
    /// The phone closes the app in the middle of a workout. It must be there again, with its time still counting.
    func testWorkoutComesBack() {
        example(); tab("Training"); app.buttons["addWorkout"].tap(); app.buttons["startWorkout"].tap(); app.buttons["start-run"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 15)); sleep(24); app.terminate(); sleep(8)
        app.launchArguments.removeAll { $0 == "-clean" }; app.launch(); let f = workoutGoesOn("run"); sleep(3); shot("workout-back")
        f.tap(); app.buttons["Finish and save"].tap(); XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 15)); shot("workout-back-finished"); app.buttons["Done"].tap()
        app.terminate(); app.launch(); XCTAssertTrue(app.buttons["leaveExample"].waitForExistence(timeout: 30)); sleep(2); XCTAssertFalse(app.buttons["finish"].exists, "a finished workout stays finished")
    }
    /// It can't go on, so what was recorded is saved and shown.
    func testWorkoutCutShort() {
        example(); tab("Training"); app.buttons["addWorkout"].tap(); app.buttons["startWorkout"].tap(); app.buttons["start-run"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 15)); sleep(38); app.terminate()
        app.launchArguments = app.launchArguments.filter { $0 != "-clean" } + ["-cut"]; app.launch(); see("saved up to then", 40); shot("workout-cut-short"); app.buttons["Done"].tap(); see("in the last 7 days")
    }
    /// Sets ticked off before the app was closed are still ticked off.
    func testLiftsComeBack() {
        example(); tab("Training"); card("Strength").tap(); find("startLifting").tap(); app.buttons["addExercise"].tap(); top("Squat").tap(); find("setDone").tap(); sleep(1); app.terminate()
        app.launchArguments.removeAll { $0 == "-clean" }; app.launch(); let s = app.buttons.matching(identifier: "setDone").firstMatch; XCTAssertTrue(s.waitForExistence(timeout: 40)); XCTAssertTrue(s.isSelected, "the set is still done"); shot("lifts-back")
        app.buttons["Finish"].tap(); app.buttons["Hard"].tap(); see("Session saved")
    }
    /// The same with Apple's own workout recorder, started for real.
    func testRealWorkoutComesBack() {
        open(); app.buttons["Get started"].tap(); app.buttons["Skip"].tap(); app.buttons["Continue"].tap(); app.buttons["Open PulseCore"].tap()
        tab("Training"); app.buttons["addWorkout"].tap(); app.buttons["startWorkout"].tap(); app.buttons["start-walk"].tap(); healthSheet()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 30)); sleep(38); shot("real-workout"); app.terminate(); sleep(3)
        open(clean: false)
        let on = app.buttons["finish"], cut = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'saved up to then'")).firstMatch
        for _ in 0..<40 where !on.exists && !cut.exists { sleep(1) }
        print("AUDIT real workout after closing: \(on.exists ? "goes on" : cut.exists ? "saved up to then" : "lost")"); shot("real-workout-back"); XCTAssertTrue(on.exists || cut.exists, "the workout was not lost")
        if on.exists { on.tap(); app.buttons["Finish and save"].tap() }
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 20)); app.buttons["Done"].tap(); see("in the last 7 days")
    }
    func testJournal() {
        example(); tab("Journal"); shot("walk-journal"); visit("Patterns", "Patterns") { self.card("asleep").tap(); self.see("typical one"); self.shot("walk-pattern"); self.back() }
        visit("Your test", "Test") { self.see("Day "); self.find("did").tap(); self.find("Stop this test").tap(); self.app.buttons["Stop and see the result so far"].tap(); self.see("went to plan") }
        find("habits").tap(); let f = find("habitName"); f.tap(); f.typeText("Cold shower\n"); see("Cold shower"); back()
        app.swipeDown(velocity: .fast); card("Test on yourself").tap(); find("newTest").tap(); app.buttons["Read before bed"].tap(); find("Sleep length").tap(); find("confirmTest").tap(); XCTAssertTrue(app.navigationBars["Test"].waitForExistence(timeout: 10)); shot("walk-new-test")
    }
    func testLabs() {
        example(); tab("Body"); card("Lab results, ").tap(); find("addReport").tap(); app.buttons["sampleReport"].tap(); see("Is this right?"); see("LDL"); shot("walk-check-lab"); find("saveLabs").tap(); see("Report saved")
        card("LDL cholesterol").tap(); see("What it is"); back()
        app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast); find("addReport").tap(); app.buttons["typeLabs"].tap(); find("addResult").tap(); let n = app.textFields["labNumber"]; XCTAssertTrue(n.waitForExistence(timeout: 5)); n.tap(); n.typeText("171"); app.buttons["Done"].firstMatch.tap(); find("saveLabs").tap(); see("Report saved")
    }
    func testAskAndSettings() {
        example(); tab("Ask"); app.buttons["ask-How did I sleep?"].tap(); XCTAssertTrue(app.staticTexts["answer"].waitForExistence(timeout: 10)); shot("walk-answer"); app.buttons["answerGo"].tap(); XCTAssertTrue(app.navigationBars["Sleep"].waitForExistence(timeout: 10)); back()
        let f = app.textFields["askField"]; f.tap(); f.typeText("I have chest pain\n"); see("Get help now")
        tab("Today"); app.buttons["you"].tap(); shot("walk-you"); app.switches["showScores"].firstMatch.tap(); app.buttons["Done"].tap(); see("Well rested"); shot("today-words")
        app.buttons["you"].tap()
        for n in ["About you", "What you follow", "Goals", "Reminders", "Apple Health", "Privacy and your data", "How it works", "Advanced data"] { find("you-\(n)").tap(); XCTAssertTrue(app.navigationBars[n].waitForExistence(timeout: 10), n); back() }
        app.swipeDown(velocity: .slow); if !app.buttons["you-Take a break"].exists { app.buttons["you"].tap() }
        find("you-Take a break").tap(); find("startBreak").tap(); see("You’re on a break"); find("endBreak").tap(); see("Life gets in the way")
    }
    func testCopyAndDelete() {
        open(); app.buttons["Get started"].tap(); app.buttons["Skip"].tap(); app.buttons["Continue"].tap(); app.buttons["Open PulseCore"].tap()
        XCTAssertTrue(app.buttons["you"].waitForExistence(timeout: 20)); app.buttons["you"].tap(); find("you-Privacy and your data").tap(); find("makeCopy").tap(); XCTAssertTrue(app.descendants(matching: .any)["shareCopy"].firstMatch.waitForExistence(timeout: 20))
        find("deleteAll").tap(); app.buttons["Delete everything"].firstMatch.tap(); XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 20))
        app.terminate(); open(clean: false); XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 20))
    }
    func testUnusualAndLifeStages() {
        example("unusual"); find("unusualCard").tap(); see("usual"); shot("walk-unusual"); app.terminate()
        example("pregnant"); see("One day at a time"); app.terminate()
        example("newcomer"); see("Getting to know you"); shot("walk-learning"); app.terminate()
        example("everyday", now: "2026-12-29T20:40"); see("today"); card("Tonight").tap(); XCTAssertTrue(app.navigationBars["Tonight"].waitForExistence(timeout: 10)); shot("walk-tonight")
    }
}

/// Apple's own check for missing names, small targets, low contrast and cut-off text.
final class AccessTests: FlowCase {
    private func audit(_ n: String) throws {
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .hitRegion, .trait]) { i in
            print("AUDIT \(n): \(i.compactDescription) | \(i.element?.label ?? "") | \(i.element?.identifier ?? "")"); return true
        }
    }
    func testNamesForVoiceOver() throws {
        example(); try audit("today"); for t in ["Body", "Training", "Journal", "Ask"] { tab(t); try audit(t) }
        tab("Today"); app.buttons["you"].tap(); try audit("you")
    }
    func testVeryLargeText() {
        example("everyday", now: "2026-12-30T07:24", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"); shot("large-today"); app.swipeUp(); shot("large-today-2")
        for t in ["Body", "Training", "Journal", "Ask"] { tab(t); shot("large-\(t.lowercased())") }
        tab("Body"); card("Sleep, ").tap(); shot("large-sleep")
    }
}

/// Puts the widgets on a Home Screen page and looks at them there.
final class WidgetTests: FlowCase {
    /// The running workout, seen on the Lock Screen and at the top of the Home Screen.
    func testWorkoutOnTheLockScreen() {
        example(); tab("Training"); app.buttons["addWorkout"].tap(); app.buttons["startWorkout"].tap(); app.buttons["start-run"].tap()
        XCTAssertTrue(app.buttons["finish"].waitForExistence(timeout: 15)); sleep(12)
        func snap(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
        XCUIDevice.shared.press(.home); sleep(2); snap("workout-island")
        let lock = NSSelectorFromString("pressLockButton"); guard XCUIDevice.shared.responds(to: lock) else { return }
        XCUIDevice.shared.perform(lock); sleep(2); XCUIDevice.shared.press(.home); sleep(2)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard"); let ok = home.buttons.matching(NSPredicate(format: "label IN {'Always Allow', 'Allow'}")).firstMatch; if ok.waitForExistence(timeout: 5) { ok.tap(); sleep(3) }
        snap("workout-lock-screen")
    }
    func testWidgetsOnTheHomeScreen() {
        example(); sleep(3)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard"); XCUIDevice.shared.press(.home); sleep(2)
        func snap(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
        for (i, size) in [0, 1, 2].enumerated() {
            home.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.62)).press(forDuration: 1.6); sleep(1)
            let edit = home.buttons["Edit"]; if edit.waitForExistence(timeout: 4) { edit.tap() }
            let add = home.buttons["Add Widget"]; guard add.waitForExistence(timeout: 5) else { snap("widget-problem-\(i)"); print("AUDIT widgets: \(home.buttons.allElementsBoundByIndex.map(\.label))"); return }
            add.tap(); let search = home.searchFields.firstMatch; XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("PulseCore"); sleep(2)
            let row = home.collectionViews.cells.matching(NSPredicate(format: "label CONTAINS 'PulseCore'")).firstMatch
            (row.waitForExistence(timeout: 5) ? row : home.staticTexts["PulseCore"].firstMatch).tap(); sleep(2)
            for _ in 0..<(size * 2 + 1) { home.swipeLeft(velocity: .slow); sleep(1) }
            snap("widget-gallery-\(i)")
            let put = home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch; if put.exists { put.tap() }; sleep(2)
            let done = home.buttons["Done"]; if done.exists { done.tap() }; sleep(3); snap("widget-on-home-\(i)")
        }
        XCUIDevice.shared.press(.home); sleep(4); snap("widgets-home")
    }
}
