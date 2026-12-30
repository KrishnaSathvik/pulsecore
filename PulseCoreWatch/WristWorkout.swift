import SwiftUI
import HealthKit
import PulseEngine

/// A workout recorded by the watch and saved to Apple Health, where the phone picks it up.
@Observable final class WristWorkout: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    private(set) var running = false
    private(set) var paused = false
    private(set) var heart: Double?
    private(set) var kcal = 0.0
    private(set) var km = 0.0
    private(set) var name = ""
    private(set) var symbol = "figure.run"
    var problem: String?
    /// Said on the start page after a workout was cut off and saved.
    private(set) var note: String?
    /// The workout under way, written down every few seconds, in case the watch closes the app.
    @ObservationIgnored private var kept: KeptWorkout?
    @ObservationIgnored private var looking = false
    private static let key = "workout-running"
    private static var saved: KeptWorkout? {
        get { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(KeptWorkout.self, from: $0) } }
        set { if let n = newValue, let d = try? JSONEncoder().encode(n) { UserDefaults.standard.set(d, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) } }
    }
    private var limits = HeartLimits(profile: Profile(), rest: nil, seen: nil, today: Day(.now, .current))
    var effort: Effort? { heart.map { limits.effort($0) } }
    func elapsed(_ d: Date) -> TimeInterval { builder?.elapsedTime(at: d) ?? kept?.elapsed(d) ?? 0 }

    func begin(_ a: Activity, _ n: String, _ s: String) async {
        // A second tap, or the app coming forward after Apple's Health question, must not start or bring back a second workout.
        guard !running, !looking else { return }
        looking = true; defer { looking = false }
        problem = nil; note = nil
        #if DEBUG
        // The simulator has no heart rate, and pictures can't answer Apple's Health question.
        if ProcessInfo.processInfo.arguments.contains("-example") { kept = KeptWorkout(activity: a, name: n, symbol: s, start: .now, example: true); name = n; symbol = s; heart = 128; kcal = 0; km = 0; paused = false; running = true; write(); return }
        #endif
        let hr = HKQuantityType(.heartRate), e = HKQuantityType(.activeEnergyBurned), w = HKQuantityType(.distanceWalkingRunning), c = HKQuantityType(.distanceCycling)
        do {
            try await store.requestAuthorization(toShare: [HKObjectType.workoutType(), e, w, c], read: [hr, e, w, c, HKQuantityType(.restingHeartRate), HKCharacteristicType(.dateOfBirth)])
            setLimits()
            let k = HKWorkoutConfiguration(); k.activityType = Self.type(a); k.locationType = [.walk, .run, .cycle, .hike].contains(a) ? .outdoor : .indoor
            let x = try HKWorkoutSession(healthStore: store, configuration: k), b = x.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: k); x.delegate = self; b.delegate = self
            let now = Date.now; x.startActivity(with: now); try await b.beginCollection(at: now)
            session = x; builder = b; name = n; symbol = s; heart = nil; kcal = 0; km = 0; paused = false; running = true
            kept = KeptWorkout(activity: a, name: n, symbol: s, start: now); write()
        } catch { problem = "This workout couldn’t start. Allow PulseCore in the Health app on your iPhone." }
    }
    private func setLimits() { var p = Profile(); p.birthYear = (try? store.dateOfBirthComponents())?.year; limits = HeartLimits(profile: p, rest: nil, seen: nil, today: Day(.now, .current)) }
    func togglePause() {
        if paused { session?.resume() } else { session?.pause() }
        paused.toggle(); let now = Date.now
        if paused { kept?.pausedAt = now } else if let p = kept?.pausedAt { kept?.pausedFor += now.timeIntervalSince(p); kept?.pausedAt = nil }
        write()
    }
    private func write() { guard var k = kept else { return }; k.last = .now; k.km = km; k.kcal = kcal; kept = k; Self.saved = k }

    /// Called when the app opens, also when the watch opens it by itself after closing it in the middle of a workout.
    func bringBack() async {
        guard !running, !looking else { return }
        looking = true; defer { looking = false }
        #if DEBUG
        if var k = Self.saved, k.example { k.goOn(at: .now); kept = k; name = k.name ?? ""; symbol = k.symbol ?? symbol; heart = 128; km = k.km; kcal = k.kcal; paused = k.pausedAt != nil; running = true; write(); return }
        #endif
        let k = Self.saved, old = HKHealthStore.isHealthDataAvailable() ? try? await store.recoverActiveWorkoutSession() : nil
        if let s = old, s.state == .running || s.state == .paused {
            let b = s.associatedWorkoutBuilder(), now = Date.now
            b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: s.workoutConfiguration); s.delegate = self; b.delegate = self
            var n = k ?? KeptWorkout(activity: .other, name: "Workout", symbol: "figure.mixed.cardio", start: s.startDate ?? now)
            n.goOn(at: now, counted: b.elapsedTime(at: now), paused: s.state == .paused)
            setLimits(); session = s; builder = b; kept = n; name = n.name ?? "Workout"; symbol = n.symbol ?? symbol; heart = nil; km = n.km; kcal = n.kcal; paused = s.state == .paused; running = true; write()
            return
        }
        old?.end()
        guard let k else { return }
        Self.saved = nil
        guard k.elapsed(k.last) >= 30 else { return }
        let words = Words(calendar: .current)
        note = await saveLate(k) ? "Your last workout is saved up to \(words.time(k.last)), when the app was closed." : "Your last workout was cut off at \(words.time(k.last)) and couldn’t be saved."
    }
    /// Puts a cut-off workout into Apple Health after the fact.
    private func saveLate(_ k: KeptWorkout) async -> Bool {
        let c = HKWorkoutConfiguration(); c.activityType = Self.type(k.activity)
        let b = HKWorkoutBuilder(healthStore: store, configuration: c, device: .local()), w = k.workout(source: "PulseCore")
        do {
            try await b.beginCollection(at: w.start)
            var s: [HKSample] = []
            if let v = w.kcal { s.append(HKQuantitySample(type: .init(.activeEnergyBurned), quantity: .init(unit: .kilocalorie(), doubleValue: v), start: w.start, end: w.end)) }
            if let v = w.km { s.append(HKQuantitySample(type: .init(w.activity == .cycle ? .distanceCycling : .distanceWalkingRunning), quantity: .init(unit: .meterUnit(with: .kilo), doubleValue: v), start: w.start, end: w.end)) }
            if !s.isEmpty { try await b.addSamples(s) }
            let rest = w.end.timeIntervalSince(w.start) - w.minutes * 60
            if rest > 1 { try await b.addWorkoutEvents([HKWorkoutEvent(type: .pause, dateInterval: .init(start: w.end.addingTimeInterval(-rest), duration: 0), metadata: nil)]) }
            try await b.endCollection(at: w.end); return try await b.finishWorkout() != nil
        } catch { return false }
    }
    func finish() async {
        defer { kept = nil; Self.saved = nil }
        guard let s = session, let b = builder else { running = false; return }
        s.end()
        do { try await b.endCollection(at: .now); _ = try await b.finishWorkout() } catch { problem = "This workout couldn’t be saved." }
        session = nil; builder = nil; running = false
    }
    static func type(_ a: Activity) -> HKWorkoutActivityType { switch a { case .walk: .walking; case .run: .running; case .cycle: .cycling; case .hike: .hiking; case .strength: .traditionalStrengthTraining; case .intervals: .highIntensityIntervalTraining; case .yoga: .yoga; default: .other } }
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError e: Error) { Task { @MainActor in self.problem = "The workout stopped unexpectedly. What was recorded is saved."; await self.finish() } }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf t: Set<HKSampleType>) {
        let h = b.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())), e = b.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        let d = [HKQuantityTypeIdentifier.distanceWalkingRunning, .distanceCycling].compactMap { b.statistics(for: HKQuantityType($0))?.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo)) }.max()
        Task { @MainActor in if let h { self.heart = h }; if let e { self.kcal = e }; if let d { self.km = d }; if let k = self.kept, Date.now.timeIntervalSince(k.last) >= 5 { self.write() } }
    }
}
struct LiveWrist: View {
    @Environment(WristWorkout.self) private var w
    private let words = Words(metric: Locale.current.measurementSystem != .us, calendar: .current)
    var body: some View {
        TabView {
            VStack(alignment: .leading, spacing: 2) {
                TimelineView(.periodic(from: .now, by: 1)) { c in let t = Int(w.elapsed(c.date)); Text(t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)).font(.system(size: 40, weight: .bold)).monospacedDigit().foregroundStyle(Ink.effort[2].1) }
                HStack(alignment: .firstTextBaseline, spacing: 5) { Text(w.heart.map { "\(Int($0))" } ?? "–").font(.system(size: 34, weight: .bold)).monospacedDigit(); Image(systemName: "heart.fill").foregroundStyle(Ink.effort[3].1) }
                Text(w.effort?.name ?? "Finding your heart rate").font(.headline)
                HStack(spacing: 3) { ForEach(0..<4, id: \.self) { i in Capsule().fill(Ink.effort[i].1.opacity(w.effort?.rawValue == i ? 1 : 0.28)).frame(height: 8) } }
                if w.km > 0.02 { Text(words.distance(w.km, places: 2)).font(.title3.weight(.semibold)) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            VStack(spacing: 10) { Button(w.paused ? "Go on" : "Pause") { w.togglePause() }.tint(.white); Button("Finish") { Task { await w.finish() } }.buttonStyle(.borderedProminent).tint(Ink.effort[1].1).foregroundStyle(.black) }
        }.tabViewStyle(.verticalPage).foregroundStyle(.white).containerBackground(Tone.training.field, for: .navigation).background(Tone.training.bottom.ignoresSafeArea())
    }
}
