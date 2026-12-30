import Foundation

/// Turns results into plain sentences. Every sentence the app says about a result is made here, so it can be read and tested in one place.
public struct Words: Sendable {
    public var metric: Bool
    public var calendar: Calendar
    public var use24: Bool
    public init(metric: Bool = false, calendar: Calendar, use24: Bool = false) { self.metric = metric; self.calendar = calendar; self.use24 = use24 }

    // Numbers

    public func hm(_ minutes: Double) -> String {
        let m = Int(minutes.rounded()), h = m / 60
        return h == 0 ? "\(m)m" : m % 60 == 0 ? "\(h)h" : "\(h)h \(m % 60)m"
    }
    /// For reading aloud and for sentences: "7 hours 12 minutes".
    public func longHM(_ minutes: Double) -> String {
        let m = Int(minutes.rounded()), h = m / 60, r = m % 60
        let a = h == 1 ? "1 hour" : "\(h) hours", b = r == 1 ? "1 minute" : "\(r) minutes"
        return h == 0 ? b : r == 0 ? a : a + " " + b
    }
    public func clock(_ minute: Double) -> String {
        let m = ((Int(minute.rounded()) % 1440) + 1440) % 1440, h = m / 60
        if use24 { return String(format: "%02d:%02d", h, m % 60) }
        return "\(h % 12 == 0 ? 12 : h % 12):\(String(format: "%02d", m % 60)) \(h < 12 ? "AM" : "PM")"
    }
    /// "10 AM", or "10:30 AM" when it isn't a full hour.
    public func hour(_ minute: Double) -> String {
        let m = ((Int(minute.rounded()) % 1440) + 1440) % 1440
        if use24 { return clock(minute) }
        return m % 60 == 0 ? "\(m / 60 % 12 == 0 ? 12 : m / 60 % 12) \(m < 720 ? "AM" : "PM")" : clock(minute)
    }
    public func pastNoon(_ m: Double) -> String { clock(m - 720) }
    public func time(_ d: Date) -> String { clock(Double(calendar.minuteOfDay(d))) }
    public static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    public static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    public func weekday(_ d: Day) -> String { Self.weekdays[d.weekday - 1] }
    public func shortWeekday(_ d: Day) -> String { String(weekday(d).prefix(3)) }
    public func date(_ d: Day) -> String { "\(Self.months[d.month - 1].prefix(3)) \(d.ymd.day)" }
    public func dateYear(_ d: Day) -> String { date(d) + ", \(d.year)" }
    public func when(_ d: Day, today: Day) -> String {
        let n = today - d
        return n == 0 ? "Today" : n == 1 ? "Yesterday" : n > 1 && n < 7 ? weekday(d) : d.year == today.year ? date(d) : dateYear(d)
    }
    public func number(_ v: Double, _ places: Int = 0) -> String {
        let f = String(format: "%.\(places)f", v), neg = f.hasPrefix("-"), p = f.drop { $0 == "-" }.split(separator: ".")
        var w = String(p[0]), o = ""
        while w.count > 3 { o = "," + w.suffix(3) + o; w = String(w.dropLast(3)) }
        let r = w + o + (p.count > 1 ? "." + p[1] : "")
        return neg && Double(f) != 0 ? "-" + r : r
    }
    public func count(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(number(Double(n))) \(n == 1 ? one : many ?? one + "s")" }

    // Units

    public func weight(_ kg: Double, places: Int = 1) -> String { number(weightValue(kg), places) + " " + weightUnit }
    public func weightValue(_ kg: Double) -> Double { metric ? kg : kg * 2.204_622_6 }
    public func kg(_ shown: Double) -> Double { metric ? shown : shown / 2.204_622_6 }
    public var weightUnit: String { metric ? "kg" : "lb" }
    public func distance(_ km: Double, places: Int = 1) -> String { number(distanceValue(km), places) + " " + (metric ? "km" : distanceValue(km) == 1 ? "mile" : "miles") }
    public func distanceValue(_ km: Double) -> Double { metric ? km : km / unitKm }
    public var unitKm: Double { metric ? 1 : 1.609_344 }
    public var distanceUnit: String { metric ? "km" : "mile" }
    /// Minutes per km in, "9:41" per the person's unit out.
    public func pace(_ perKm: Double) -> String { let s = Int((perKm * unitKm * 60).rounded()); return "\(s / 60):" + String(format: "%02d", s % 60) }
    public func height(_ cm: Double) -> String { if metric { return number(cm) + " cm" }; let i = Int((cm / 2.54).rounded()); return "\(i / 12) ft \(i % 12) in" }
    public func length(_ cm: Double) -> String { metric ? number(cm) + " cm" : number(cm / 2.54, 1) + " in" }
    public func water(_ ml: Double) -> String { metric ? number(ml / 1000, 1) + " L" : number(ml / 29.5735) + " oz" }
    /// A change in temperature, never a body temperature.
    public func warmer(_ c: Double) -> String { let v = metric ? c : c * 1.8; return (v >= 0.05 ? "+" : v <= -0.05 ? "-" : "") + number(abs(v), 1) + (metric ? "°C" : "°F") }
    public func temperature(_ c: Double) -> String { number(metric ? c : c * 1.8 + 32, 1) + (metric ? "°C" : "°F") }

    // Recovery

    public func recoveryTitle(_ r: Recovery) -> String {
        switch r.word { case .better: "You’re extra well recovered"; case .well: "You’re well recovered"; case .fair: "You’re recovered enough"; case .low: "Your body is still catching up" }
    }
    public func recoveryShort(_ r: Recovery) -> String { switch r.word { case .better: "Extra rested"; case .well: "Well rested"; case .fair: "Rested enough"; case .low: "Still catching up" } }
    public func recoveryAdvice(_ r: Recovery) -> String {
        switch r.word { case .better, .well: "A normal or a hard day should both feel fine."; case .fair: "A normal day should feel fine."; case .low: "If you can, keep today lighter. How you feel counts more." }
    }
    /// The two parts that moved the score most, in one sentence.
    public func recoveryWhy(_ r: Recovery) -> String {
        let s = r.parts.sorted { abs($0.points) > abs($1.points) }
        let main = s.filter { [.sleep, .heart, .variation].contains($0.kind) }
        let bits = main.prefix(2).sorted { $0.kind == .sleep && $1.kind != .sleep }.map(phrase)
        guard let a = bits.first else { return "" }
        guard bits.count > 1 else { return a.prefix(1).uppercased() + a.dropFirst() + "." }
        let mixed = (main[0].push > -0.35) != (main[1].push > -0.35)
        let t = a + (mixed ? ", but " : " and ") + bits[1]
        return t.prefix(1).uppercased() + t.dropFirst() + "."
    }
    func phrase(_ p: RecoveryPart) -> String {
        switch p.kind {
        case .sleep: p.value < p.low ? "you slept less than usual" : p.value > p.high ? "you slept longer than usual" : "you slept as long as usual"
        case .heart: p.push < -1.28 ? "your heart rate stayed higher than usual" : p.push > 1.28 ? "your heart rate was lower than usual" : "your heart is resting well"
        case .variation: p.push < -1.28 ? "your heartbeat varied less than usual" : p.push > 1.28 ? "your heartbeat varied more than usual, a sign of rest" : "your heartbeat varied as usual"
        case .load: p.push < -0.6 ? "you trained more than usual lately" : "your training was about usual"
        case .breathing: p.push < -0.5 ? "you breathed faster than usual" : "your breathing was as usual"
        case .temperature: p.push < -0.3 ? "your wrist temperature was off your usual" : "your temperature was as usual"
        }
    }
    public func partName(_ k: RecoveryPart.Kind) -> String {
        switch k { case .variation: "Heartbeat variation"; case .heart: "Heart rate asleep"; case .sleep: "Sleep"; case .load: "Recent training"; case .breathing: "Breathing"; case .temperature: "Wrist temperature" }
    }
    public func partValue(_ p: RecoveryPart) -> String {
        switch p.kind {
        case .variation: place(p.value, p.low, p.high); case .heart: number(p.value) + " bpm"; case .sleep: hm(p.value)
        case .load: p.value < 0.75 ? "Less than usual" : p.value <= 1.25 ? "Usual" : "More than usual"
        case .breathing: number(p.value, 1) + " a minute"; case .temperature: warmer(p.value - (p.low + p.high) / 2)
        }
    }
    /// For a measurement whose own number means nothing to anyone.
    public func place(_ v: Double, _ low: Double, _ high: Double) -> String { v < low ? "Lower than usual" : v > high ? "Higher than usual" : "Usual" }
    /// What this part did, in words.
    public func partEffect(_ p: RecoveryPart) -> String { p.points >= 1.5 ? "Raised it" : p.points <= -1.5 ? "Lowered it" : "About usual" }

    // Usual ranges

    public func against(_ v: Double, _ u: Usual, _ f: (Double) -> String) -> String {
        let r = "\(f(u.low)) to \(f(u.high))"
        switch u.place(v) {
        case .below: return "Below your usual range, \(r)."
        case .lowEnd: return "The low end of your usual range, \(r)."
        case .inside: return "Right in your usual range, \(r)."
        case .highEnd: return "The high end of your usual range, \(r)."
        case .above: return "Above your usual range, \(r)."
        }
    }

    // Signs

    public func signName(_ s: Sign) -> String { switch s { case .restingHeart: "Resting heart rate"; case .variation: "Heartbeat variation"; case .breathing: "Breathing"; case .wristTemp: "Wrist temperature"; case .oxygen: "Blood oxygen" } }
    public func signShort(_ s: Sign) -> String { switch s { case .restingHeart: "Resting\nheart"; case .variation: "Heartbeat\nvariation"; case .breathing: "Breaths\na minute"; case .wristTemp: "Wrist\ntemp."; case .oxygen: "Blood\noxygen" } }
    public func signValue(_ r: SignReading) -> String {
        switch r.sign { case .restingHeart: number(r.value); case .variation: r.inside ? "Usual" : r.distance > 0 ? "Higher" : "Lower"; case .breathing: number(r.value, 1); case .wristTemp: warmer(r.value - r.usual.middle); case .oxygen: number(r.value) + "%" }
    }
    public func signLong(_ r: SignReading) -> String {
        switch r.sign { case .restingHeart: number(r.value) + " beats a minute"; case .variation: r.inside ? "Usual" : r.distance > 0 ? "Higher than usual" : "Lower than usual"; case .breathing: number(r.value, 1) + " breaths a minute"; case .wristTemp: warmer(r.value - r.usual.middle) + " from your usual"; case .oxygen: number(r.value) + "%" }
    }
    public func signsTitle(_ r: [SignReading]) -> String {
        let out = r.filter { !$0.inside }
        if r.isEmpty { return "Nothing recorded last night" }
        if out.isEmpty { return "Everything was in your usual range" }
        if out.count == 1 { return "\(signName(out[0].sign)) was \(out[0].distance > 0 ? "higher" : "lower") than usual" }
        return "\(["", "", "Two", "Three", "Four", "Five"][min(5, out.count)]) things were outside your usual"
    }
    public func unusualTitle(_ u: Unusual) -> String {
        switch u.kind {
        case .several: return "\(["", "", "Two", "Three", "Four", "Five"][min(5, u.signs.count)]) things were different last night"
        case .lasting: return "\(signName(u.signs[0].sign)) has been \(u.signs[0].distance > 0 ? "higher" : "lower") for \(u.nights) nights"
        case .one: return "\(signName(u.signs[0].sign)) was much \(u.signs[0].distance > 0 ? "higher" : "lower") than usual"
        }
    }

    // Sleep

    public func sleepTitle(_ n: Night, usual: Usual?) -> String {
        guard let u = usual else { return "You slept \(longHM(n.asleep))." }
        return against(n.asleep, u, hm)
    }
    public func bedtimeTitle(_ r: SleepBook.Rhythm, _ spread: Double) -> String {
        spread <= 60 ? "You fell asleep within the same hour every night" : spread <= 120 ? "You fell asleep within two hours every night" : "Your bedtime moved around this week"
    }
    public func regularityWord(_ v: Double) -> String { v >= 85 ? "Very regular" : v >= 70 ? "Fairly regular" : v >= 50 ? "Somewhat irregular" : "Irregular" }

    // Energy

    public func energyTitle(_ e: EnergyDay) -> String {
        let word = e.now.map { $0.value >= 66 ? "High now" : $0.value >= 40 ? "Medium now" : "Low now" } ?? "Yesterday"
        guard let n = e.now else { return bestTime(e) }
        if let d = e.dip, d.minute > n.minute { return "\(word). It often dips around \(hour(roundHour(d.minute)))." }
        if n.minute < e.best.minute { return "\(word). Best around \(hour(roundHour(e.best.minute)))." }
        return "\(word). It winds down from here."
    }
    public func roundHour(_ m: Int) -> Double { (Double(m) / 30).rounded() * 30 }
    public func bestTime(_ e: EnergyDay) -> String {
        let m = e.best.minute % 1440
        return m < 12 * 60 ? "Mornings are your best time" : m < 17 * 60 ? "Afternoons are your best time" : "Evenings are your best time"
    }
    public func level(_ v: Double) -> String { v < 3.5 ? "Calm" : v < 6 ? "Medium" : "Tense" }
    public func stressTitle(_ g: [StressModel.Cell]) -> String {
        let known = g.filter { $0.level != nil }
        guard known.count >= 20, let top = known.max(by: { $0.level! < $1.level! }) else { return "Not enough still hours yet" }
        if top.level! < 4.6 { return "Mostly calm, all week" }
        let part = top.block < 3 ? "mornings" : top.block < 6 ? "afternoons" : "evenings"
        return "Tensest on \(Self.weekdays[top.weekday - 1]) \(part)"
    }

    // Training

    public func activity(_ a: Activity) -> String {
        switch a { case .walk: "Walk"; case .run: "Run"; case .hike: "Hike"; case .cycle: "Bike ride"; case .swim: "Swim"; case .strength: "Strength"; case .functional: "Gym workout"; case .intervals: "Intervals"; case .yoga: "Yoga"; case .pilates: "Pilates"; case .row: "Rowing"; case .stairs: "Stairs"; case .dance: "Dance"; case .boxing: "Boxing"; case .sport: "Sport"; case .elliptical: "Elliptical"; case .wheelchair: "Wheelchair"; case .other: "Workout" }
    }
    /// In a list of choices "Workout" says nothing next to "Run", so it is called Other there.
    public func choice(_ a: Activity) -> String { a == .other ? "Other" : activity(a) }
    public func loadTitle(_ b: Training.Balance) -> String { switch b.word { case .lighter: "A lighter week than usual"; case .same: "About as much as usual"; case .more: "More than usual"; case .muchMore: "A lot more than usual" } }
    public func effortTitle(_ e: [Double]) -> String {
        let t = e.reduce(0, +)
        guard t > 0 else { return "No workouts yet this week." }
        let k = e[0] / t
        return k > 0.5 ? "More than half was easy" : e[2] + e[3] > t * 0.4 ? "A lot of it was hard" : "A mix of easy and steady"
    }

    // Patterns

    public func outcomeName(_ o: Outcome) -> String {
        switch o { case .fallAsleep: "Time to fall asleep"; case .sleepLength: "Sleep length"; case .awake: "Time awake at night"; case .deep: "Deep sleep"; case .sleepingHeart: "Heart rate asleep"; case .variation: "Heartbeat variation"; case .recovery: "Recovery"; case .energyFelt: "Energy you felt"; case .moodFelt: "Mood"; case .stressSeen: "Stress" }
    }
    public func outcomeUnit(_ o: Outcome) -> String { switch o { case .fallAsleep, .awake, .deep: "Minutes"; case .sleepLength: "Hours"; case .sleepingHeart: "Beats a minute"; case .variation: "Higher means more variation"; case .recovery: "Recovery"; case .energyFelt, .moodFelt: "Your answer, 1 to 5"; case .stressSeen: "Calm to tense" } }
    public func outcomeValue(_ o: Outcome, _ v: Double) -> String {
        switch o { case .fallAsleep, .awake, .deep: number(v) + " min"; case .sleepLength: hm(v); case .sleepingHeart: number(v) + " bpm"; case .variation, .recovery: number(v); case .energyFelt, .moodFelt: number(v, 1) + " of 5"; case .stressSeen: level(v).lowercased() }
    }
    public func change(_ o: Outcome, _ d: Double) -> String {
        let up = d > 0
        switch o {
        case .fallAsleep: return up ? "It took you longer to fall asleep" : "You fell asleep faster"
        case .sleepLength: return up ? "You slept longer" : "You slept less"
        case .awake: return up ? "You were awake more at night" : "You were awake less at night"
        case .deep: return up ? "You got more deep sleep" : "You got less deep sleep"
        case .sleepingHeart: return up ? "Your heart beat faster at night" : "Your heart rested lower at night"
        case .variation: return up ? "Your heartbeat varied more at night" : "Your heartbeat varied less at night"
        case .recovery: return up ? "You recovered better" : "You recovered less"
        case .energyFelt: return up ? "You felt more energy the next day" : "You felt less energy the next day"
        case .moodFelt: return up ? "Your mood was better the next day" : "Your mood was lower the next day"
        case .stressSeen: return up ? "Your body was tenser" : "Your body was calmer"
        }
    }
    public func onDays(_ h: Habit?) -> String {
        guard let h else { return "on those days" }
        return switch h.id {
        case "walk": "on days you walked"; case "coffeeLate": "after late coffee"; case "alcohol": "after alcohol"; case "mealLate": "after eating late"; case "screens": "after a screen in bed"
        case "sunlight": "on days with morning light"; case "read": "on nights you read"; case "meditate": "on days you meditated"; case "workLate": "after working late"; case "exerciseLate": "after late exercise"
        case "stretch": "on days you stretched"; case "social": "on days with people"; case "travel": "on travel days"; case "nap": "on days with a nap"
        default: "on days with “\(h.name)”" }
    }
    /// Short names for the two sides of a comparison.
    public func sides(_ h: Habit?) -> (with: String, without: String) {
        guard let h else { return ("With it", "Without it") }
        return switch h.id {
        case "walk": ("Walked 30 min or more", "Walked less"); case "coffeeLate": ("Late coffee", "No late coffee"); case "alcohol": ("Alcohol", "No alcohol"); case "mealLate": ("Ate late", "Ate earlier")
        case "screens": ("Screen in bed", "No screen"); case "sunlight": ("Morning light", "No morning light"); case "read": ("Read", "Didn’t read"); case "meditate": ("Meditated", "Didn’t meditate"); case "workLate": ("Worked late", "Didn’t work late")
        case "exerciseLate": ("Late exercise", "No late exercise"); case "stretch": ("Stretched", "Didn’t stretch"); case "social": ("With people", "Quieter day"); case "travel": ("Traveled", "At home"); case "nap": ("Nap", "No nap")
        default: ("Said yes", "Said no") }
    }
    /// How a habit reads in the middle of a sentence: "less coffee", "more walking".
    public func alsoSentence(_ h: Habit?) -> String { h.map { "“\($0.name)” often fell on the same days, so that could be part of it." } ?? "" }
    public func patternTitle(_ p: Pattern, _ h: Habit?) -> String { change(p.outcome, p.difference) + " " + onDays(h) }

    // Goals

    public func goalName(_ g: Goal.Kind, _ habits: [Habit]) -> String {
        switch g {
        case .sleepHours(let h): "Sleep \(number(h, h == h.rounded() ? 0 : 1)) hours"; case .sameBedtime: "Go to bed around the same time"; case .activeMinutes(let m): "Be active \(number(m)) minutes a week"
        case .strengthDays: "Do strength training"; case .stepsDays(let s): "Walk \(number(s)) steps"; case .water(let ml): "Drink \(water(ml)) of water"
        case .habit(let id): habits.first { $0.id == id }?.name ?? "Your habit"; case .custom(let s): s
        }
    }
}
