import Foundation

// Everything the person tells the app. This file is theirs: it is never rebuilt, only exported or deleted.

public enum Sex: String, Codable, Sendable, CaseIterable { case female, male, unsaid }

public struct Profile: Codable, Sendable, Equatable {
    public var birthYear: Int?
    public var sex: Sex = .unsaid
    /// cm
    public var height: Double?
    /// Hours of sleep the person says they need. Nil means worked out from their nights.
    public var sleepNeed: Double?
    /// When they want to be up, minutes after midnight.
    public var wakeAt: Int?
    /// Highest heart rate they have really seen, if they know it.
    public var topHeart: Double?
    public var irregularShifts = false
    public init() {}
    public func age(_ today: Day) -> Int? { birthYear.map { max(0, today.year - $0) } }
}

/// Subjects a person can switch on. The first group is on from the start.
public enum Topic: String, Codable, Sendable, CaseIterable, Identifiable, CodingKeyRepresentable {
    case sleep, heart, energy, movement, training, journal
    case weight, food, cycle, pregnancy, menopause, labs, medicines, pressure
    public var id: String { rawValue }
    public var optional: Bool { ![.sleep, .heart, .energy, .movement, .training, .journal].contains(self) }
    public var codingKey: CodingKey { RawKey(stringValue: rawValue)! }
    public init?<T: CodingKey>(codingKey: T) { self.init(rawValue: codingKey.stringValue) }
}

public struct Settings: Codable, Sendable, Equatable {
    public var showNumbers = true
    public var follows: Set<Topic> = [.sleep, .heart, .energy, .movement, .training, .journal]
    public var metric: Bool = false
    public var lock = false
    public var saveToHealth = false
    public var useAppleModel = true
    public var reminders = Reminders()
    /// One-time hints that were closed. Optional, so notes saved before this existed still open.
    public var tipsSeen: Set<String>?
    /// The first day a recovery was shown.
    public var recoveryMet: Day?
    public init() {}
}

public struct Reminders: Codable, Sendable, Equatable {
    public var morning = false, morningAt = 8 * 60
    public var bedtime = false
    public var checkIn = false, checkInAt = 20 * 60
    public var week = false
    public var unusual = false
    public var medicines = false
    public var quietFrom = 22 * 60, quietTo = 7 * 60
    public init() {}
    public var any: Bool { morning || bedtime || checkIn || week || unusual || medicines }
}

public enum Answer: Int, Codable, Sendable { case no, yes }

public struct Habit: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: String, name: String, symbol: String
    /// Asked in the check-in.
    public var on: Bool
    /// Where the answer comes from without asking, if Health has it.
    public var from: Automatic?
    public var custom: Bool
    public enum Automatic: Codable, Sendable, Equatable, Hashable {
        case atLeast(Metric, Double), walked(Double), workoutAfter(Int)
    }
    public init(id: String, name: String, symbol: String, on: Bool = true, from: Automatic? = nil, custom: Bool = false) { self.id = id; self.name = name; self.symbol = symbol; self.on = on; self.from = from; self.custom = custom }

    public static let starter: [Habit] = [
        .init(id: "walk", name: "Walked 30 minutes or more", symbol: "figure.walk", from: .walked(30)),
        .init(id: "coffeeLate", name: "Coffee after 2 PM", symbol: "cup.and.saucer.fill"),
        .init(id: "alcohol", name: "Alcohol", symbol: "wineglass.fill"),
        .init(id: "mealLate", name: "Ate within 2 hours of bed", symbol: "fork.knife"),
        .init(id: "screens", name: "Screen in bed", symbol: "iphone"),
        .init(id: "sunlight", name: "Outside in the morning", symbol: "sun.max.fill"),
        .init(id: "read", name: "Read before bed", symbol: "book.fill", on: false),
        .init(id: "meditate", name: "Meditated", symbol: "brain.head.profile", on: false, from: .atLeast(.mindful, 1)),
        .init(id: "workLate", name: "Worked in the evening", symbol: "laptopcomputer", on: false),
        .init(id: "exerciseLate", name: "Exercise after 7 PM", symbol: "moon.fill", on: false, from: .workoutAfter(19 * 60)),
        .init(id: "stretch", name: "Stretched", symbol: "figure.flexibility", on: false),
        .init(id: "social", name: "Time with people", symbol: "person.2.fill", on: false),
        .init(id: "travel", name: "Traveled", symbol: "airplane", on: false),
        .init(id: "nap", name: "Took a nap", symbol: "bed.double.fill", on: false)
    ]
}

public enum Feeling: Int, Codable, Sendable, CaseIterable { case rough = 1, okay = 2, good = 3 }

public struct CheckIn: Codable, Sendable, Equatable {
    public var feeling: Feeling?
    /// 1 to 5 each. Nil means not answered.
    public var energy: Int?, stress: Int?, mood: Int?, focus: Int?, soreness: Int?, sleepLiked: Int?
    public var habits: [String: Answer] = [:]
    public var symptoms: Set<String> = []
    public var note = ""
    public var at: Date?
    public init() {}
    public var isEmpty: Bool { feeling == nil && energy == nil && stress == nil && mood == nil && focus == nil && soreness == nil && sleepLiked == nil && habits.isEmpty && symptoms.isEmpty && note.isEmpty }
}

public let symptomChoices = ["Headache", "Sore throat", "Cough", "Fever", "Upset stomach", "Cramps", "Back pain", "Dizzy", "Allergies", "Tired all day", "Tender breasts", "Bloated"]

// Strength

public enum Muscle: String, Codable, Sendable, CaseIterable { case legs, back, chest, shoulders, arms, core }

public struct Exercise: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: String, name: String, muscle: Muscle, bodyweight: Bool, custom: Bool
    public init(_ id: String, _ name: String, _ muscle: Muscle, bodyweight: Bool = false, custom: Bool = false) { self.id = id; self.name = name; self.muscle = muscle; self.bodyweight = bodyweight; self.custom = custom }
    /// A plank is held, so its sets count seconds instead of reps.
    public var timed: Bool { id == "plank" }
    public static let library: [Exercise] = [
        .init("squat", "Squat", .legs), .init("frontSquat", "Front squat", .legs), .init("legPress", "Leg press", .legs), .init("lunge", "Lunge", .legs),
        .init("romanian", "Romanian deadlift", .legs), .init("legCurl", "Leg curl", .legs), .init("legExtension", "Leg extension", .legs), .init("calf", "Calf raise", .legs), .init("hipThrust", "Hip thrust", .legs),
        .init("deadlift", "Deadlift", .back), .init("row", "Barbell row", .back), .init("dumbbellRow", "Dumbbell row", .back), .init("pulldown", "Lat pulldown", .back), .init("pullup", "Pull-up", .back, bodyweight: true), .init("cableRow", "Seated cable row", .back),
        .init("bench", "Bench press", .chest), .init("incline", "Incline press", .chest), .init("dumbbellPress", "Dumbbell press", .chest), .init("pushup", "Push-up", .chest, bodyweight: true), .init("fly", "Chest fly", .chest), .init("dip", "Dip", .chest, bodyweight: true),
        .init("overhead", "Overhead press", .shoulders), .init("lateral", "Lateral raise", .shoulders), .init("facePull", "Face pull", .shoulders), .init("rearFly", "Rear fly", .shoulders),
        .init("curl", "Biceps curl", .arms), .init("hammer", "Hammer curl", .arms), .init("triceps", "Triceps pushdown", .arms), .init("skull", "Lying triceps extension", .arms),
        .init("plank", "Plank", .core, bodyweight: true), .init("crunch", "Crunch", .core, bodyweight: true), .init("legRaise", "Leg raise", .core, bodyweight: true), .init("carry", "Farmer’s carry", .core)
    ]
}

public struct LiftSet: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID, kg: Double, reps: Int, left: Int? /* reps they could still have done */, done: Bool
    public init(id: UUID = UUID(), kg: Double, reps: Int, left: Int? = nil, done: Bool = true) { self.id = id; self.kg = kg; self.reps = reps; self.left = left; self.done = done }
}
public struct LiftEntry: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID, exercise: String, sets: [LiftSet]
    public init(id: UUID = UUID(), exercise: String, sets: [LiftSet]) { self.id = id; self.exercise = exercise; self.sets = sets }
}
public struct LiftSession: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID, start: Date, minutes: Double, entries: [LiftEntry], felt: Int?, name: String
    public init(id: UUID = UUID(), start: Date, minutes: Double, entries: [LiftEntry], felt: Int? = nil, name: String = "Strength") { self.id = id; self.start = start; self.minutes = minutes; self.entries = entries; self.felt = felt; self.name = name }
}
public struct Routine: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID, name: String, exercises: [String]
    public init(id: UUID = UUID(), name: String, exercises: [String]) { self.id = id; self.name = name; self.exercises = exercises }
}

// Goals

public struct Goal: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: Codable, Sendable, Equatable, Hashable {
        case sleepHours(Double), sameBedtime, activeMinutes(Double), strengthDays(Int), stepsDays(Double), water(Double), habit(String), custom(String)
    }
    public var id: UUID, kind: Kind, perWeek: Int, since: Day, paused: Bool
    public init(id: UUID = UUID(), kind: Kind, perWeek: Int, since: Day, paused: Bool = false) { self.id = id; self.kind = kind; self.perWeek = perWeek; self.since = since; self.paused = paused }
}

public struct Break: Codable, Sendable, Equatable, Identifiable {
    public enum Reason: String, Codable, Sendable, CaseIterable { case rest, ill, injured, vacation, other }
    public var id: UUID, reason: Reason, from: Day, to: Day?
    public init(id: UUID = UUID(), reason: Reason, from: Day, to: Day?) { self.id = id; self.reason = reason; self.from = from; self.to = to }
    public func covers(_ d: Day) -> Bool { d >= from && (to.map { d <= $0 } ?? true) }
}

// Tests on yourself

public enum Outcome: String, Codable, Sendable, CaseIterable, Identifiable {
    case fallAsleep, sleepLength, awake, deep, sleepingHeart, variation, recovery, energyFelt, moodFelt, stressSeen
    public var id: String { rawValue }
}

public struct Trial: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID, habit: String, habitName: String, outcome: Outcome, start: Day
    /// One entry a day: true means do it, false means don't.
    public var plan: [Bool]
    /// What really happened, by day. Missing days are not counted.
    public var did: [Day: Bool]
    public var ended: Bool
    public init(id: UUID = UUID(), habit: String, habitName: String, outcome: Outcome, start: Day, plan: [Bool], did: [Day: Bool] = [:], ended: Bool = false) {
        self.id = id; self.habit = habit; self.habitName = habitName; self.outcome = outcome; self.start = start; self.plan = plan; self.did = did; self.ended = ended
    }
    public var last: Day { start + (plan.count - 1) }
    public func planned(_ d: Day) -> Bool? { let i = d - start; return plan.indices.contains(i) ? plan[i] : nil }
}

// Labs

public struct LabValue: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID
    /// Catalog id, or "custom:" and the name as printed.
    public var marker: String
    public var printedName: String, value: Double, unit: String
    /// "<" or ">" when the lab could only say below or above.
    public var sign: String?
    /// The lab's own range, exactly as printed.
    public var low: Double?, high: Double?
    public init(id: UUID = UUID(), marker: String, printedName: String, value: Double, unit: String, sign: String? = nil, low: Double? = nil, high: Double? = nil) {
        self.id = id; self.marker = marker; self.printedName = printedName; self.value = value; self.unit = unit; self.sign = sign; self.low = low; self.high = high
    }
    public enum Place: Sendable { case below, inside, above, noRange }
    public var place: Place {
        if low == nil && high == nil { return .noRange }
        if let l = low, value < l { return .below }
        if let h = high, value > h { return .above }
        return .inside
    }
}
public struct LabReport: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID, day: Day, lab: String, values: [LabValue]
    /// File name of the original in the app's protected folder.
    public var file: String?
    public init(id: UUID = UUID(), day: Day, lab: String, values: [LabValue], file: String? = nil) { self.id = id; self.day = day; self.lab = lab; self.values = values; self.file = file }
}

// Medicines

public struct Medicine: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID, name: String, amount: String, times: [Int], supplement: Bool, from: Day, to: Day?
    public init(id: UUID = UUID(), name: String, amount: String, times: [Int], supplement: Bool = false, from: Day, to: Day? = nil) { self.id = id; self.name = name; self.amount = amount; self.times = times; self.supplement = supplement; self.from = from; self.to = to }
}

// Life stages

public struct CycleInfo: Codable, Sendable, Equatable {
    /// Added by hand. Health records are merged in when the cycle is worked out.
    public var flow: [Day: Flow] = [:]
    public var hormonalBirthControl = false
    public init() {}
}
public struct Pregnancy: Codable, Sendable, Equatable {
    public var due: Day, born: Day?, feeding = false
    public init(due: Day, born: Day? = nil) { self.due = due; self.born = born }
}
public enum MenopauseStage: String, Codable, Sendable, CaseIterable { case notSure, before, during, after }
public struct Menopause: Codable, Sendable, Equatable {
    public struct Flash: Codable, Sendable, Equatable, Identifiable { public var at: Date, strength: Int, night: Bool; public var id: Date { at }
        public init(at: Date, strength: Int, night: Bool) { self.at = at; self.strength = strength; self.night = night } }
    public var stage: MenopauseStage = .notSure, flashes: [Flash] = [], therapySince: Day?
    public init() {}
}

/// A value typed in by hand, such as weight or a cup of water.
public struct Entry: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID, metric: Metric, value: Double, at: Date
    public init(id: UUID = UUID(), metric: Metric, value: Double, at: Date) { self.id = id; self.metric = metric; self.value = value; self.at = at }
}

/// What was going on when something looked unusual.
public struct SignNote: Codable, Sendable, Equatable { public var reasons: Set<String>, note: String; public init(reasons: Set<String>, note: String) { self.reasons = reasons; self.note = note } }

public struct Records: Codable, Sendable, Equatable {
    public var version = 1
    public var profile = Profile()
    public var settings = Settings()
    public var checkIns: [Day: CheckIn] = [:]
    public var habits: [Habit] = Habit.starter
    public var exercises: [Exercise] = []
    public var routines: [Routine] = []
    public var lifts: [LiftSession] = []
    public var addedWorkouts: [Workout] = []
    public var workoutFelt: [UUID: Int] = [:]
    public var goals: [Goal] = []
    public var breaks: [Break] = []
    public var trials: [Trial] = []
    public var labs: [LabReport] = []
    public var medicines: [Medicine] = []
    /// Doses taken, by day: medicine id and time of day.
    public var taken: [Day: Set<String>] = [:]
    public var cycle = CycleInfo()
    public var pregnancy: Pregnancy?
    public var menopause = Menopause()
    public var entries: [Entry] = []
    public var pressure: [Pressure] = []
    public var weightGoal: Double?
    public var signNotes: [Day: SignNote] = [:]
    public var savedPatterns: Set<String> = []
    /// Day the last period of recovery history starts fresh, such as after a birth.
    public var freshStart: Day?
    public init() {}

    public func follows(_ s: Topic) -> Bool { settings.follows.contains(s) }
    public func onBreak(_ d: Day) -> Break? { breaks.last { $0.covers(d) } }
    public func exercise(_ id: String) -> Exercise? { exercises.first { $0.id == id } ?? Exercise.library.first { $0.id == id } }
    public var allExercises: [Exercise] { (Exercise.library + exercises).sorted { $0.name < $1.name } }
}
