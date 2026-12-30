import SwiftUI
import HealthKit
import ActivityKit
import PulseEngine

/// A workout recorded on the phone. Heart rate comes from a watch, earbuds or chest strap if one is sending it to Health.
@Observable final class WorkoutSession: NSObject {
    private(set) var activity: PulseEngine.Activity?
    private(set) var start: Date?
    private(set) var pausedFor: TimeInterval = 0
    private(set) var pausedAt: Date?
    private(set) var heart: Double?
    private(set) var km = 0.0
    private(set) var kcal = 0.0
    private(set) var trace: [Double] = []
    private(set) var seconds: [Double] = [0, 0, 0, 0]
    /// The finished workout, until its result has been looked at.
    var finished: Workout?
    private(set) var problem: String?
    /// Waiting for Apple Health to answer or to start recording.
    private(set) var starting = false
    /// Set when the app was closed in the middle and the workout could not go on. The time it was closed.
    private(set) var cutAt: Date?

    var running: Bool { activity != nil }
    var paused: Bool { pausedAt != nil }
    @ObservationIgnored private weak var app: AppModel?
    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    @ObservationIgnored private var card: ActivityKit.Activity<WorkoutActivity>?
    @ObservationIgnored private var tick: Task<Void, Never>?
    /// Used in example mode and in tests, where no sensor sends anything.
    @ObservationIgnored private var pretend = false
    /// Written down every few seconds, in case the phone closes the app.
    @ObservationIgnored private var kept: KeptWorkout?
    /// A workout that was cut off, waiting for the person's own notes to be open.
    @ObservationIgnored private var cut: KeptWorkout?

    init(_ app: AppModel) { self.app = app; super.init() }

    func elapsed(_ now: Date) -> TimeInterval { start.map { (pausedAt ?? now).timeIntervalSince($0) - pausedFor } ?? 0 }
    var effort: Effort? { guard let h = heart, let l = app?.a.limits else { return nil }; return l.effort(h) }

    static func type(_ a: PulseEngine.Activity) -> HKWorkoutActivityType {
        switch a { case .walk: .walking; case .run: .running; case .hike: .hiking; case .cycle: .cycling; case .swim: .swimming; case .strength: .traditionalStrengthTraining; case .functional: .functionalStrengthTraining; case .intervals: .highIntensityIntervalTraining; case .yoga: .yoga; case .pilates: .pilates; case .row: .rowing; case .stairs: .stairClimbing; case .dance: .cardioDance; case .boxing: .boxing; case .elliptical: .elliptical; case .wheelchair: .wheelchairWalkPace; default: .other }
    }

    func begin(_ a: PulseEngine.Activity, example: Bool) async {
        // A second tap while Apple Health is still answering must not start a second workout.
        guard !running, !starting else { return }
        starting = true; defer { starting = false }
        problem = nil; finished = nil; cutAt = nil; heart = nil; km = 0; kcal = 0; trace = []; seconds = [0, 0, 0, 0]; pausedFor = 0; pausedAt = nil; pretend = example
        if !example {
            guard HKHealthStore.isHealthDataAvailable() else { problem = "This iPhone can’t record workouts."; return }
            var opened: HKWorkoutSession?
            do {
                try await store.requestAuthorization(toShare: [.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)], read: [.workoutType(), HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)])
                let c = HKWorkoutConfiguration(); c.activityType = Self.type(a); c.locationType = [.walk, .run, .hike, .cycle].contains(a) ? .outdoor : .indoor
                let s = try HKWorkoutSession(healthStore: store, configuration: c), b = s.associatedWorkoutBuilder()
                b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: c); s.delegate = self; b.delegate = self
                let now = Date.now
                opened = s; s.startActivity(with: now)
                // Written down before anything else, so it can't be lost even if the phone closes the app this very second.
                app?.store.keep(KeptWorkout(activity: a, start: now))
                try await b.beginCollection(at: now)
                session = s; builder = b; start = now
            } catch { opened?.end(); app?.store.keep(nil as KeptWorkout?); problem = "The workout couldn’t start. PulseCore needs to be allowed to save workouts in Apple Health."; return }
        }
        if example || start == nil { start = .now }
        activity = a
        kept = KeptWorkout(activity: a, start: start!, example: example); note()
        showCard(); loop()
    }
    /// Writes down where the workout is now.
    private func note() {
        guard var k = kept else { return }
        k.last = .now; k.pausedFor = pausedFor; k.pausedAt = pausedAt; k.km = km; k.kcal = kcal; k.heart = trace
        kept = k; app?.store.keep(k)
    }

    // MARK: After the app was closed

    /// Called when the app opens. Goes on with the workout if it is still running, or sets it aside to be saved by `settle`.
    func bringBack(example: Bool) async {
        guard !running, !starting, cut == nil, let app, var k = app.store.keptWorkout else { return }
        guard k.example == example else { if example { return }; app.store.keep(nil as KeptWorkout?); return }
        pretend = example
        if example {
            #if DEBUG
            if Launch.has("-cut") { cut = k; return }
            #endif
            k.goOn(at: .now)
        } else {
            let old = try? await store.recoverActiveWorkoutSession()
            guard let s = old, s.state == .running || s.state == .paused else { old?.end(); cut = k; return }
            let b = s.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: s.workoutConfiguration); s.delegate = self; b.delegate = self
            session = s; builder = b
            k.goOn(at: .now, counted: b.elapsedTime(at: .now), paused: s.state == .paused)
        }
        activity = k.activity; start = k.start; pausedFor = k.pausedFor; pausedAt = k.pausedAt; km = k.km; kcal = k.kcal; trace = k.heart; heart = nil
        kept = k; note()
        if let c = ActivityKit.Activity<WorkoutActivity>.activities.first { card = c; updateCard() } else { showCard() }
        loop()
    }
    /// Once the notes are open: works out the time at each level again, and saves a workout that could not go on.
    func settle() async {
        guard let app else { return }
        if running { seconds = [0, 0, 0, 0]; for b in trace where b > 0 { seconds[app.a.limits.effort(b).rawValue] += 5 } }
        guard let k = cut else { return }
        cut = nil
        var w = k.workout(source: "PulseCore")
        if w.minutes >= 0.5 {
            if !k.example, let id = await saveLate(w) { w.id = id }
            app.change { r in r.addedWorkouts.append(w) }; finished = w; cutAt = w.end
        }
        app.store.keep(nil as KeptWorkout?)
    }
    /// Puts a cut-off workout into Apple Health after the fact.
    private func saveLate(_ w: Workout) async -> UUID? {
        let c = HKWorkoutConfiguration(); c.activityType = Self.type(w.activity)
        let b = HKWorkoutBuilder(healthStore: store, configuration: c, device: .local())
        do {
            try await b.beginCollection(at: w.start)
            var s: [HKSample] = []
            if let v = w.kcal { s.append(HKQuantitySample(type: .init(.activeEnergyBurned), quantity: .init(unit: .kilocalorie(), doubleValue: v), start: w.start, end: w.end)) }
            if let v = w.km { s.append(HKQuantitySample(type: .init(w.activity == .cycle ? .distanceCycling : .distanceWalkingRunning), quantity: .init(unit: .meterUnit(with: .kilo), doubleValue: v), start: w.start, end: w.end)) }
            if !s.isEmpty { try await b.addSamples(s) }
            // A pause is written into the workout, so Health counts the same minutes.
            let rest = w.end.timeIntervalSince(w.start) - w.minutes * 60
            if rest > 1 { try await b.addWorkoutEvents([HKWorkoutEvent(type: .pause, dateInterval: .init(start: w.end.addingTimeInterval(-rest), duration: 0), metadata: nil)]) }
            try await b.endCollection(at: w.end)
            return try await b.finishWorkout()?.uuid
        } catch { return nil }
    }
    private func loop() {
        tick?.cancel()
        tick = Task { [weak self] in
            var n = 0
            while !Task.isCancelled { try? await Task.sleep(for: .seconds(1)); guard let self, self.running else { return }; n += 1; self.second(n) }
        }
    }
    private func second(_ n: Int) {
        guard !paused else { return }
        if pretend { let t = elapsed(.now); heart = (112 + 34 * (1 - exp(-t / 60)) + 4 * sin(t / 7)).rounded(); if activity.map({ [.run, .walk, .hike].contains($0) }) == true { km += 1 / 355.0 }; kcal += 0.16 }
        if let e = effort { seconds[e.rawValue] += 1 }
        if n % 5 == 0 { trace.append(heart ?? 0); note(); updateCard() }
    }
    func togglePause() {
        if let p = pausedAt { pausedFor += Date.now.timeIntervalSince(p); pausedAt = nil; session?.resume() } else { pausedAt = .now; session?.pause() }
        note(); updateCard()
    }
    func finish() async {
        guard let a = activity, let s = start, let app else { return }
        let end = Date.now, mins = elapsed(end) / 60
        tick?.cancel()
        var w = Workout(activity: a, start: s, minutes: max(mins, 0.1), km: km > 0.02 ? km : nil, kcal: kcal > 1 ? kcal.rounded() : nil, step: 5, heart: trace, source: "PulseCore")
        if let x = session, let b = builder {
            x.stopActivity(with: end); x.end()
            do { try await b.endCollection(at: end); if let h = try await b.finishWorkout() { w.id = h.uuid } } catch { app.say("The workout is kept here, but Apple Health didn’t take it.") }
        }
        // Shown right away. Once Health has it, the copy from Health is used instead.
        if w.minutes >= 0.5 || pretend { app.change { r in r.addedWorkouts.append(w) }; finished = w }
        clear()
        await card?.end(nil, dismissalPolicy: .immediate); card = nil
    }
    func throwAway() async {
        tick?.cancel(); session?.end(); builder?.discardWorkout(); clear()
        await card?.end(nil, dismissalPolicy: .immediate); card = nil
    }
    private func clear() { kept = nil; app?.store.keep(nil as KeptWorkout?); activity = nil; start = nil; session = nil; builder = nil; pausedAt = nil }

    // MARK: Lock Screen

    private var state: WorkoutActivity.ContentState {
        let all = max(1, seconds.reduce(0, +)), w = app?.words
        return .init(start: (start ?? .now).addingTimeInterval(pausedFor), paused: paused, pausedAt: elapsed(.now), heart: heart.map { Int($0) }, effort: effort?.rawValue, distance: km > 0.02 ? w?.distance(km, places: 2) : nil, mix: seconds.map { $0 / all })
    }
    /// A card can outlive the app if the phone closes it in the middle of a workout.
    static func removeOldCards() { let old = ActivityKit.Activity<WorkoutActivity>.activities; guard !old.isEmpty else { return }; Task { for x in old { await x.end(nil, dismissalPolicy: .immediate) } } }
    private func showCard() {
        Self.removeOldCards()
        guard let a = activity, let w = app?.words, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        card = try? ActivityKit.Activity.request(attributes: .init(name: w.activity(a), symbol: a.symbol), content: .init(state: state, staleDate: nil))
    }
    private func updateCard() { let s = state, c = card; Task { await c?.update(.init(state: s, staleDate: .now.addingTimeInterval(120))) } }
}

extension WorkoutSession: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) { Task { @MainActor in self.problemHappened() } }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
        let bpm = b.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        let e = b.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        let d = (b.statistics(for: HKQuantityType(.distanceWalkingRunning)) ?? b.statistics(for: HKQuantityType(.distanceCycling)))?.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo))
        Task { @MainActor in self.took(bpm, e, d) }
    }
    private func took(_ b: Double?, _ e: Double?, _ d: Double?) { if let b { heart = b }; if let e { kcal = e }; if let d { km = d } }
    private func problemHappened() { problem = "Apple Health stopped the workout. What was recorded so far is kept." }
}
