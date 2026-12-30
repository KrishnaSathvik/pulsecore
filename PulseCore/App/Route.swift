import SwiftUI
import PulseEngine

enum Tab_: String, Hashable { case today, body, training, journal, ask }

/// Every screen that can be opened from somewhere else.
enum Route: Hashable {
    case recovery(Day), signs(Day), unusual(Day)
    case sleep(Day), sleepTime, tonight
    case heart(Day), variation, recordings, recording(UUID), pressure
    case energy(Day), stressDay(Day)
    case movement
    case workouts, workout(UUID), strength, exercise(String), fitness
    case weight, food, cycle, pregnancy, menopause, medicines
    case labs, lab(String), labReport(UUID)
    case day(Day), habits, patterns, pattern(String), trials, trial(UUID)
    case lookBack, years
    case about, follows, goals, breaks, reminders, health, privacy, advanced, how
}

/// Things that come up over the current screen because they start and end something.
enum Sheet: Identifiable, Hashable {
    case you, checkIn(Day), add, start, past, lift(String?), live, breathe, addLab, newTrial(String?, Outcome?), follow, addWeight, addPressure, addFood, flash
    var id: Self { self }
}

extension AskAnswer.Go {
    func route(_ today: Day) -> Route? {
        switch self {
        case .recovery: .recovery(today); case .sleep: .sleep(today); case .sleepTime: .sleepTime; case .tonight: .tonight; case .heart: .heart(today); case .variation: .variation
        case .energy: .energy(today); case .fitness: .fitness; case .patterns: .patterns; case .labs: .labs; case .weight: .weight; case .food: .food; case .movement: .movement; case .cycle: .cycle
        case .unusual: .unusual(today); case .lookBack: .lookBack; case .how: .how; case .pressure: .pressure; case .recordings: .recordings
        case .training, .checkIn: nil
        }
    }
}

extension Activity {
    var symbol: String {
        switch self { case .walk: "figure.walk"; case .run: "figure.run"; case .hike: "figure.hiking"; case .cycle: "figure.outdoor.cycle"; case .swim: "figure.pool.swim"; case .strength: "dumbbell.fill"; case .functional: "figure.strengthtraining.functional"; case .intervals: "figure.highintensity.intervaltraining"; case .yoga: "figure.yoga"; case .pilates: "figure.pilates"; case .row: "figure.rower"; case .stairs: "figure.stair.stepper"; case .dance: "figure.dance"; case .boxing: "figure.boxing"; case .sport: "sportscourt.fill"; case .elliptical: "figure.elliptical"; case .wheelchair: "figure.roll"; case .other: "figure.mixed.cardio" }
    }
}
extension Topic {
    var name: String { switch self { case .sleep: "Sleep"; case .heart: "Heart"; case .energy: "Energy and stress"; case .movement: "Movement"; case .training: "Training"; case .journal: "Journal"; case .weight: "Weight"; case .food: "Food and drinks"; case .cycle: "Cycle"; case .pregnancy: "Pregnancy and after"; case .menopause: "Menopause"; case .labs: "Lab results"; case .medicines: "Medicines"; case .pressure: "Blood pressure" } }
    var about: String { switch self { case .sleep: "How long, how deep, and when to go to bed"; case .heart: "Resting heart rate and how it changes"; case .energy: "Your best hours and your tense ones"; case .movement: "Steps, walking and daylight"; case .training: "Workouts, strength and fitness"; case .journal: "How you feel and what you did"
        case .weight: "The weekly average, not the daily ups and downs"; case .food: "What you eat and drink, from Health or typed in"; case .cycle: "Your period, and how your body changes with it"; case .pregnancy: "Week by week, and the months after birth"; case .menopause: "Hot flashes, sleep, and what changes"; case .labs: "Blood tests from a photo, a PDF or typed in"; case .medicines: "What you take and when"; case .pressure: "Readings from your cuff" } }
    var symbol: String { switch self { case .sleep: "moon.stars.fill"; case .heart: "heart.fill"; case .energy: "bolt.fill"; case .movement: "figure.walk"; case .training: "figure.run"; case .journal: "book.closed.fill"; case .weight: "scalemass.fill"; case .food: "fork.knife"; case .cycle: "circle.dotted"; case .pregnancy: "figure.and.child.holdinghands"; case .menopause: "thermometer.sun.fill"; case .labs: "testtube.2"; case .medicines: "pills.fill"; case .pressure: "gauge.with.dots.needle.50percent" } }
    var tone: Tone { switch self { case .sleep: .sleep; case .heart, .pressure: .heart; case .energy: .energy; case .movement: .movement; case .training: .training; case .journal: .pattern; case .weight: .weight; case .food: .food; case .cycle: .cycle; case .pregnancy: .pregnancy; case .menopause: .menopause; case .labs, .medicines: .labs } }
    var route: Route? { switch self { case .weight: .weight; case .food: .food; case .cycle: .cycle; case .pregnancy: .pregnancy; case .menopause: .menopause; case .labs: .labs; case .medicines: .medicines; case .pressure: .pressure; default: nil } }
}
