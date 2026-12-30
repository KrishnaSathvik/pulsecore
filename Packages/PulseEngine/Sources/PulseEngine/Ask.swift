import Foundation

/// A question the app can answer from its own results. The words come from the calculations, not from a language model.
public struct AskAnswer: Sendable, Equatable {
    public enum Go: String, Sendable { case recovery, sleep, sleepTime, tonight, heart, variation, energy, training, fitness, patterns, labs, weight, food, movement, cycle, unusual, lookBack, how, checkIn, pressure, recordings }
    public var title: String
    public var lines: [String]
    public var go: Go?
    public var goName: String?
    /// Where the numbers came from.
    public var basis: String
    /// Follow-up questions that make sense now.
    public var next: [String]
    /// Every number a rewording is allowed to use.
    public var numbers: Set<String> { AskAnswer.numbers(in: ([title] + lines).joined(separator: " ")) }
    public static func numbers(in s: String) -> Set<String> {
        var out: Set<String> = [], cur = ""
        for c in s + " " { if c.isNumber || ((c == "." || c == "," || c == ":") && !cur.isEmpty) { cur.append(c) } else if !cur.isEmpty { while let l = cur.last, !l.isNumber { cur.removeLast() }; out.insert(cur.replacingOccurrences(of: ",", with: "")); cur = "" } }
        return out
    }
    /// A reworded answer is used only if it brings no number of its own and says nothing medical.
    public func accepts(_ reworded: String) -> Bool {
        let t = reworded.lowercased(), banned = ["diagnos", "disease", "disorder", "you should see", "medication", "treatment", "cure", "because of", "caused by"]
        return !reworded.isEmpty && reworded.count < 600 && Self.numbers(in: reworded).isSubset(of: numbers) && !banned.contains { t.contains($0) && !(lines.joined().lowercased().contains($0)) }
    }
}

public extension Analysis {
    static let starterQuestions = ["Why is my recovery like this?", "How did I sleep?", "What helps me sleep?", "When should I go to bed?", "Is my resting heart rate changing?", "Am I training more than usual?", "What is different this month?", "What does heartbeat variation mean?"]

    func ask(_ q: String) -> AskAnswer {
        let t = " " + q.lowercased().replacingOccurrences(of: "?", with: " ").replacingOccurrences(of: "'", with: "’") + " "
        func has(_ w: String...) -> Bool { w.contains { t.contains($0) } }
        if has("chest pain", "can’t breathe", "cannot breathe", "heart attack", "stroke", "faint", "suicid", "kill myself", "hurt myself") { return urgent(has("suicid", "kill myself", "hurt myself")) }
        if has("what is", "what’s", "what does", " mean", "explain"), let m = meaning(t) { return m }
        if has("helps me", "what affects", "what helps", "pattern", "makes me", "what hurts", "affect") { return askPatterns(t) }
        if has("bed", "tonight", "asleep by") && !has("last night", "bedtime over") { return askTonight() }
        if has("unusual", "different today", "getting sick", "getting ill", "sick", "wrong", "off today") { return askUnusual() }
        if has("this month", "last month") { return askSpan(.month) }
        if has("this week", "last week", "past week") && !has("sleep", "train", "exercis", "workout") { return askSpan(.week) }
        if has("this year", "last year", "past year") { return askSpan(.year) }
        if has("lab", "cholesterol", "blood test", "vitamin", "ferritin", "a1c", "glucose", "iron", "thyroid", "testosterone") { return askLabs(t) }
        if has("blood pressure") { return askPressure() }
        if has("sleep", "slept", "deep", " rem ", "tired") { return askSleep(week: has("week", "lately", "usually", "enough")) }
        if has("resting heart", "heart rate", "pulse", "heart") && !has("variation", "variab", "hrv") { return askHeart() }
        if has("variation", "variab", "hrv") { return askVariation() }
        if has("train", "exercis", "workout", "running", " run", "too much", "active", "fit", "vo2") { return has("fit", "vo2") ? askFitness() : askTraining() }
        if has("stress", "tense", "calm") { return askStress() }
        if has("energy") { return askEnergy() }
        if has("weight", "weigh") { return askWeight() }
        if has("steps", "walk", "move") { return askSteps() }
        if has("recover", "rest", "ready", "push", "today", "feel") { return askRecovery() }
        if has("period", "cycle") { return askCycle() }
        return .init(title: "I can’t answer that from your data", lines: ["I can only use what this phone has recorded or what you wrote down. Try one of these."], basis: "", next: Array(Self.starterQuestions.prefix(5)))
    }

    private func urgent(_ mind: Bool) -> AskAnswer {
        mind ? .init(title: "Please talk to someone right now", lines: ["If you might hurt yourself, call your local emergency number. In the US and Canada you can call or text 988 at any hour.", "This app can’t help with this, and a person can."], basis: "", next: [])
            : .init(title: "Get help now", lines: ["If this is happening to you, call your local emergency number.", "This app can’t check for an emergency, even when its numbers look normal."], basis: "", next: [])
    }
    private func meaning(_ t: String) -> AskAnswer? {
        let all: [([String], String, [String], AskAnswer.Go?)] = [
            (["variation", "variab", "hrv"], "Heartbeat variation is how much the time between beats changes", ["It is normal for the gaps to differ a little. More variation at night often goes with being rested, less with stress, alcohol or a hard day.", "It is very personal, so only compare it with your own usual."], .variation),
            (["resting heart"], "Resting heart rate is how fast your heart beats when you’re still", ["It often gets lower as people get fitter, and higher after a short night, alcohol, or when a cold is coming."], .heart),
            (["recovery"], "Recovery is our estimate of how rested your body is", ["It looks at last night’s heartbeat variation, heart rate and sleep, and compares each with your own last two months.", "It isn’t a medical score, and how you feel counts more."], .recovery),
            (["stress"], "Stress here means your body was worked up while you sat still", ["It comes from your heart rate. Coffee, heat or excitement can look the same as worry. A watch can’t know the reason."], .energy),
            (["energy"], "Energy is our estimate of how fresh you are through the day", ["It uses your sleep, your usual rhythm, your recovery and what you did. It has nothing to do with calories."], .energy),
            ([" rem"], "REM is the part of sleep when you dream most", ["It comes mostly toward the morning, so a short night cuts it first."], .sleep),
            (["deep sleep"], "Deep sleep is when it’s hardest to wake you", ["Most of it comes in the first hours of the night."], .sleep),
            (["fitness", "vo2"], "Fitness is how much oxygen your body can use when you work hard", ["Your watch estimates it from walks, runs and hikes outside. Higher is fitter, and it changes slowly."], .fitness),
            (["usual"], "Your usual range is what is normal for you", ["It covers the middle 80% of your own last 60 days. About one day in five will be outside it without anything being wrong."], .how)
        ]
        return all.first { $0.0.contains { t.contains($0) } }.map { .init(title: $0.1, lines: $0.2, go: $0.3, goName: "See yours", basis: "A definition, not a result.", next: ["How did I sleep?", "Why is my recovery like this?"]) }
    }
    private var night: String { "From last night and your last 60 days." }
    private func none(_ what: String, _ go: AskAnswer.Go? = nil) -> AskAnswer { .init(title: "Not enough yet to say", lines: [what], go: go, basis: "", next: Array(Self.starterQuestions.prefix(3))) }

    private func askRecovery() -> AskAnswer {
        switch recovery(today) {
        case .ready(let r):
            var l = [words.recoveryWhy(r)]
            if let p = r.parts.min(by: { $0.points < $1.points }), p.points <= -1.5 { l.append("What lowered it most: \(words.partName(p.kind).lowercased()), \(words.partValue(p).lowercasedStart).") } else if let p = r.parts.max(by: { $0.points < $1.points }), p.points >= 1.5 { l.append("What raised it most: \(words.partName(p.kind).lowercased()), \(words.partValue(p).lowercasedStart).") }
            l.append(words.recoveryAdvice(r))
            return .init(title: words.recoveryTitle(r), lines: l, go: .recovery, goName: "See every part", basis: night, next: ["How did I sleep?", "Am I training more than usual?", "What helps me sleep?"])
        case .learning(let n, let k): return none("Recovery needs \(k) nights with your watch on. You have \(n) so far.", .recovery)
        case .onBreak: return .init(title: "You’re on a break", lines: ["Recovery is paused until you come back. Nothing is being held against you."], basis: "", next: ["How did I sleep?"])
        case .notSuited: return .init(title: "Recovery is switched off during pregnancy", lines: ["Heart rate and temperature change on purpose in these months, so a general score would be misleading."], go: .heart, goName: "See your heart", basis: "", next: ["How did I sleep?"])
        case .noNight: return none("There is no sleep from last night. Recovery comes from what your watch sees while you sleep.")
        }
    }
    private func askSleep(week: Bool) -> AskAnswer {
        guard let n = sleep[today] ?? sleep[today - 1] else { return none("There is no sleep recorded for last night.", .sleep) }
        if week {
            let x = sleep.recent(14, upTo: today), s = sleep.short(need.minutes, upTo: today)
            guard x.count >= 7 else { return none("This needs a week of nights. You have \(x.count).", .sleepTime) }
            return .init(title: "You slept \(words.hm(Stats.mean(x.map(\.asleep)))) a night over two weeks", lines: ["You seem to need about \(words.hm(need.minutes)).", s.minutes > 60 ? "Added up, you are about \(words.hm(s.minutes)) short." : "That adds up. You aren’t short on sleep."], go: .sleepTime, goName: "See your sleep over time", basis: "From \(x.count) nights.", next: ["When should I go to bed?", "What helps me sleep?"])
        }
        var l = [words.sleepTitle(n, usual: usualSleep(before: n.day))]
        if n.main.hasStages { l.append("\(words.hm(n.main.minutes(.deep))) was deep sleep and \(words.hm(n.main.minutes(.rem))) was REM. You were awake for \(words.hm(n.main.awake)).") }
        return .init(title: "You slept \(words.hm(n.asleep))", lines: l, go: .sleep, goName: "See your night", basis: night, next: ["Am I sleeping enough?", "When should I go to bed?", "What helps me sleep?"])
    }
    private func askTonight() -> AskAnswer {
        guard sleep.recent(28, upTo: today).count >= 5 else { return none("This needs five nights of sleep first.", .tonight) }
        let wake = records.profile.wakeAt ?? Int((sleep.rhythm(upTo: today)?.up ?? 1125) - 720), t = sleep.tonight(need: need.minutes, short: sleep.short(need.minutes, upTo: today).minutes, wake: wake, d: today)
        return .init(title: "Lights out around \(words.pastNoon((t.lightsOut / 5).rounded() * 5))", lines: ["That leaves time to fall asleep and get \(words.hm(need.minutes)) of sleep by \(words.clock(Double(wake))).", "You usually take \(words.number(t.toFallAsleep)) minutes to fall asleep."], go: .tonight, goName: "Plan tonight", basis: "From your last 28 nights.", next: ["Am I sleeping enough?", "What helps me sleep?"])
    }
    private func askHeart() -> AskAnswer {
        guard let v = data.latest(.restingHeart, upTo: today), let u = baseline.usual(.restingHeart, before: v.day) else { return none("This needs 14 days of resting heart rate.", .heart) }
        let old = data.series(.restingHeart, today - 190, today - 160).map(\.value), new = data.series(.restingHeart, today - 14, today).map(\.value)
        var l = [words.against(v.value, u) { words.number($0) }]
        if old.count >= 7, new.count >= 5 { let a = Stats.mean(old), b = Stats.mean(new); l.append(abs(b - a) < 1.5 ? "It has stayed about the same for six months." : "Six months ago it was around \(words.number(a)). Now it is around \(words.number(b)).") }
        return .init(title: "\(words.number(v.value)) beats a minute at rest", lines: l, go: .heart, goName: "See your heart", basis: "From your last 60 days.", next: ["What does resting heart rate mean?", "Is anything unusual today?"])
    }
    private func askVariation() -> AskAnswer {
        guard let v = data.latest(.variation, upTo: today), let u = baseline.usual(.variation, before: v.day) else { return none("This needs 14 nights with your watch on.", .variation) }
        return .init(title: "Your heartbeat varied \(u.contains(v.value) ? "as usual" : v.value > u.high ? "more than usual" : "less than usual")", lines: ["More variation at night often goes with being rested. It is very personal, so only compare it with your own usual."], go: .variation, goName: "See it over time", basis: "From your last 60 nights.", next: ["What does heartbeat variation mean?"])
    }
    private func askTraining() -> AskAnswer {
        let w = workouts(from: today - 6, to: today)
        guard let b = loadBalance else { return none("This needs four weeks of workouts. There are \(w.count) in the last week.", .training) }
        return .init(title: words.loadTitle(b), lines: ["\(words.hm(w.reduce(0) { $0 + $1.minutes })) over \(words.count(w.count, "workout")) in the last 7 days.", b.word == .muchMore ? "That is a big jump. An easier day or two is a normal part of training." : "This compares your last week with your last four."], go: .training, goName: "See your week", basis: "From your workouts and heart rate.", next: ["Is my fitness changing?", "Why is my recovery like this?"])
    }
    private func askFitness() -> AskAnswer {
        let x = data.series(.fitness, today - 365, today)
        guard let l = x.last, x.count >= 4 else { return none("Your watch estimates fitness from walks, runs and hikes outside. There are too few yet.", .fitness) }
        let old = Stats.mean(x.prefix(max(1, x.count / 6)).map(\.value)), new = Stats.mean(x.suffix(max(1, x.count / 6)).map(\.value))
        return .init(title: abs(new - old) < 0.7 ? "Your fitness is steady" : new > old ? "Your fitness is going up" : "Your fitness has dipped a little", lines: ["Your latest is \(words.number(l.value, 1)). It was around \(words.number(old, 1)) \(x[0].day < today - 300 ? "a year ago" : "in " + Words.months[x[0].day.month - 1])."], go: .fitness, goName: "See your fitness", basis: "Apple’s estimate from outdoor workouts.", next: ["What does fitness mean?", "Am I training more than usual?"])
    }
    private func askStress() -> AskAnswer {
        guard stress.ready, let a = stressHistory[today - 1] else { return none("This needs about a week of wearing your watch through the day.", .energy) }
        return .init(title: "Yesterday was \(a < 3.5 ? "mostly calm" : a < 6 ? "in the middle" : "tense")", lines: [words.stressTitle(stress.grid(upTo: today - 1)) + " over the last four weeks.", "This is about your body, not your mood. A watch can’t know the reason."], go: .energy, goName: "See your days", basis: "From your heart rate while still.", next: ["What does stress mean?", "What helps me stay calm?"])
    }
    private func askEnergy() -> AskAnswer {
        guard let e = energy(today) ?? energy(today - 1) else { return none("Energy needs last night’s sleep.", .energy) }
        var l = [words.energyTitle(e)]
        if let d = e.dip { l.append("The afternoon dip usually comes around \(words.hour((Double(d.minute) / 60).rounded() * 60)).") }
        return .init(title: words.bestTime(e), lines: l, go: .energy, goName: "See your day", basis: "Our estimate from sleep, your rhythm and what you did.", next: ["How did I sleep?", "What does energy mean?"])
    }
    private func askUnusual() -> AskAnswer {
        let r = signs(today)
        guard !r.isEmpty else { return none("Nothing was recorded last night, so there is nothing to compare.") }
        guard let u = unusual(today) else { return .init(title: "Nothing unusual last night", lines: [words.signsTitle(r) + ".", "This only covers what a watch can see. If you feel unwell, trust that."], go: .heart, goName: "See your heart", basis: night, next: ["How did I sleep?", "Why is my recovery like this?"]) }
        return .init(title: words.unusualTitle(u), lines: u.signs.map { "\(words.signName($0.sign)): \(words.signLong($0))." } + ["This happens with short nights, alcohol, hard days, travel, or before a cold. The app can’t tell which."], go: .unusual, goName: "Take a look", basis: night, next: ["How did I sleep?"])
    }
    private func askSpan(_ s: Span) -> AskAnswer {
        let c = lookBack(s)
        guard !c.isEmpty else { return none("There isn’t enough from this \(s.rawValue) yet.", .lookBack) }
        let clear = c.filter(\.clear)
        return .init(title: lookBackTitle(c, s), lines: clear.prefix(4).map { "\(words.topicName($0.topic)): \(words.topicValue($0.topic, $0.now)). \(words.changeNote($0, s))." }, go: .lookBack, goName: "Look back", basis: "The last \(s == .week ? "7 days" : s == .month ? "30 days" : "12 months") next to the ones before.", next: ["How did I sleep?", "Is my fitness changing?"])
    }
    private func askPatterns(_ t: String) -> AskAnswer {
        let p = patterns().filter { $0.sure > .tooEarly }, about: [Outcome] = t.contains("sleep") ? [.fallAsleep, .sleepLength, .awake, .deep] : t.contains("recover") ? [.recovery, .variation, .sleepingHeart] : t.contains("calm") || t.contains("stress") ? [.stressSeen] : t.contains("energy") ? [.energyFelt] : Outcome.allCases
        let f = p.filter { about.contains($0.outcome) }
        guard let top = f.first else { return .init(title: "No clear pattern yet", lines: ["Patterns need at least 10 days with a habit and 10 without. A short check-in each day is enough."], go: .checkIn, goName: "Check in", basis: "", next: ["How did I sleep?"]) }
        return .init(title: words.patternTitle(top, habit(top.habit)), lines: f.prefix(3).map { let s = words.sides(habit($0.habit)); return "\(s.with): \(words.outcomeValue($0.outcome, $0.withMiddle)). \(s.without): \(words.outcomeValue($0.outcome, $0.withoutMiddle))." } + ["These go together. That doesn’t prove one leads to the other."], go: .patterns, goName: "See your patterns", basis: "From your check-ins and your last 90 days.", next: ["When should I go to bed?", "Why is my recovery like this?"])
    }
    private func askLabs(_ t: String) -> AskAnswer {
        let l = records.latestLabs
        guard !l.isEmpty else { return .init(title: "No lab results yet", lines: ["You can add a report from a photo or a PDF. It is read on this phone."], go: .labs, goName: "Add a report", basis: "", next: Array(Self.starterQuestions.prefix(3))) }
        if let m = Marker.all.filter({ m in l[m.id] != nil && (m.aliases + [m.name.lowercased()]).contains { t.contains(" " + $0) } }).max(by: { $0.name.count < $1.name.count }), let r = l[m.id] {
            let h = records.labHistory(m.id)
            var x = [m.about, rangeLine(r.value)]
            if h.count > 1 { x.append("Before that it was \(words.number(h[h.count - 2].value, h[h.count - 2].value < 10 ? 1 : 0)), on \(words.dateYear(h[h.count - 2].day)).") }
            return .init(title: "\(m.name) was \(words.number(r.value.value, r.value.value < 10 ? 1 : 0)) \(r.value.unit) on \(words.date(r.day))", lines: x, go: .labs, goName: "See all results", basis: "From your lab report.", next: ["What is different this year?"])
        }
        let out = l.filter { [.above, .below].contains($0.value.value.place) }
        return .init(title: out.isEmpty ? "All your latest results are in the lab’s range" : "\(words.count(out.count, "result is", "results are")) outside the lab’s range", lines: out.sorted { $0.key < $1.key }.prefix(4).map { "\($0.value.value.printedName): \(words.number($0.value.value.value, $0.value.value.value < 10 ? 1 : 0)) \($0.value.value.unit). \(rangeLine($0.value.value))" } + ["A doctor can tell you what a result means for you."], go: .labs, goName: "See all results", basis: "From your lab reports.", next: [])
    }
    func rangeLine(_ v: LabValue) -> String {
        let f = { (x: Double) in words.number(x, x == x.rounded() ? 0 : x < 10 && abs(x * 10 - (x * 10).rounded()) > 0.001 ? 2 : 1) }
        let r = v.low != nil && v.high != nil ? "\(f(v.low!)) to \(f(v.high!))" : v.high != nil ? "under \(f(v.high!))" : v.low != nil ? "over \(f(v.low!))" : ""
        return switch v.place { case .inside: "Inside the lab’s range, \(r)."; case .above: "Above the lab’s range, \(r)."; case .below: "Below the lab’s range, \(r)."; case .noRange: "The lab gave no range." }
    }
    private func askPressure() -> AskAnswer {
        guard let p = data.pressure.last else { return none("There are no blood pressure readings yet.", .pressure) }
        let r = data.pressure.suffix(8)
        return .init(title: "Your last reading was \(words.number(p.upper)) over \(words.number(p.lower))", lines: r.count > 2 ? ["Your last \(r.count) average \(words.number(Stats.mean(r.map(\.upper)))) over \(words.number(Stats.mean(r.map(\.lower))))."] : [], go: .pressure, goName: "See every reading", basis: "From your cuff or what you typed in.", next: [])
    }
    private func askWeight() -> AskAnswer {
        let s = BodyMath.smooth(data.series(.weight, today - 90, today))
        guard records.follows(.weight), let l = s.last, let f = s.first(where: { $0.day >= today - 30 }) else { return none("There are too few weights to say.", .weight) }
        let c = l.value - f.value
        return .init(title: abs(c) < 0.3 ? "Your weight is steady" : "Your weight went \(c > 0 ? "up" : "down") by \(words.weight(abs(c))) this month", lines: ["The average of your last week is \(words.weight(l.value)). Single days jump around because of water and food."], go: .weight, goName: "See your weight", basis: "From weekly averages.", next: [])
    }
    private func askSteps() -> AskAnswer {
        let x = data.series(.steps, today - 7, today - 1).map(\.value)
        guard x.count >= 3 else { return none("There are too few days with steps.", .movement) }
        let u = Stats.median(data.series(.steps, today - 67, today - 8).map(\.value))
        return .init(title: "About \(words.number((Stats.mean(x) / 100).rounded() * 100)) steps a day this week", lines: u > 0 ? ["Your usual is around \(words.number((u / 100).rounded() * 100))."] : [], go: .movement, goName: "See your movement", basis: "From your phone and watch.", next: ["Am I training more than usual?"])
    }
    private func askCycle() -> AskAnswer {
        guard records.follows(.cycle) else { return .init(title: "You aren’t following your cycle", lines: ["You can switch it on under Body, Add to Body."], basis: "", next: Array(Self.starterQuestions.prefix(3))) }
        guard let n = cycle.next(after: today) else { return none("This needs three periods to work from.", .cycle) }
        return .init(title: "Your next period is likely around \(words.date(n.likely))", lines: ["It could be any day from \(words.date(n.from)) to \(words.date(n.to)).", "Don’t use this to prevent or plan a pregnancy."], go: .cycle, goName: "See your cycle", basis: "From your last \(cycle.recentLengths.count) cycles.", next: [])
    }
}
extension String { var lowercasedStart: String { prefix(1).lowercased() + dropFirst() } }
