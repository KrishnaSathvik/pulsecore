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
    private var limits = HeartLimits(profile: Profile(), rest: nil, seen: nil, today: Day(.now, .current))
    var effort: Effort? { heart.map { limits.effort($0) } }
    func elapsed(_ d: Date) -> TimeInterval { builder?.elapsedTime(at: d) ?? 0 }

    func begin(_ a: Activity, _ n: String, _ s: String) async {
        problem = nil
        let hr = HKQuantityType(.heartRate), e = HKQuantityType(.activeEnergyBurned), w = HKQuantityType(.distanceWalkingRunning), c = HKQuantityType(.distanceCycling)
        do {
            try await store.requestAuthorization(toShare: [HKObjectType.workoutType(), e, w, c], read: [hr, e, w, c, HKQuantityType(.restingHeartRate), HKCharacteristicType(.dateOfBirth)])
            var p = Profile(); p.birthYear = (try? store.dateOfBirthComponents())?.year
            limits = HeartLimits(profile: p, rest: nil, seen: nil, today: Day(.now, .current))
            let k = HKWorkoutConfiguration(); k.activityType = Self.type(a); k.locationType = [.walk, .run, .cycle, .hike].contains(a) ? .outdoor : .indoor
            let x = try HKWorkoutSession(healthStore: store, configuration: k), b = x.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: k); x.delegate = self; b.delegate = self
            let now = Date.now; x.startActivity(with: now); try await b.beginCollection(at: now)
            session = x; builder = b; name = n; symbol = s; heart = nil; kcal = 0; km = 0; paused = false; running = true
        } catch { problem = "This workout couldn’t start. Allow PulseCore in the Health app on your iPhone." }
    }
    func togglePause() { if paused { session?.resume() } else { session?.pause() }; paused.toggle() }
    func finish() async {
        guard let s = session, let b = builder else { running = false; return }
        s.end()
        do { try await b.endCollection(at: .now); _ = try await b.finishWorkout() } catch { problem = "This workout couldn’t be saved." }
        session = nil; builder = nil; running = false
    }
    static func type(_ a: Activity) -> HKWorkoutActivityType { switch a { case .walk: .walking; case .run: .running; case .cycle: .cycling; case .hike: .hiking; case .strength: .traditionalStrengthTraining; case .intervals: .highIntensityIntervalTraining; case .yoga: .yoga; default: .other } }
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError e: Error) { Task { @MainActor in self.problem = "The workout stopped unexpectedly."; self.running = false } }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf t: Set<HKSampleType>) {
        let h = b.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())), e = b.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        let d = [HKQuantityTypeIdentifier.distanceWalkingRunning, .distanceCycling].compactMap { b.statistics(for: HKQuantityType($0))?.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo)) }.max()
        Task { @MainActor in if let h { self.heart = h }; if let e { self.kcal = e }; if let d { self.km = d } }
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
