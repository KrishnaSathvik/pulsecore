import Foundation
import HealthKit
import PulseEngine

/// Reads Apple Health and boils it down to what the calculations need. Raw samples are never kept.
actor HealthReader {
    static var available: Bool { HKHealthStore.isHealthDataAvailable() }
    let store = HKHealthStore()
    private let cal: Calendar
    private var watching: [HKObserverQuery] = []
    init(calendar: Calendar) { cal = calendar }

    // MARK: What is read, by subject

    nonisolated static let units: [(Metric, HKQuantityTypeIdentifier, HKUnit, Double, Bool)] = {
        let bpm = HKUnit.count().unitDivided(by: .minute()), g = HKUnit.gram(), mg = HKUnit.gramUnit(with: .milli)
        // metric, type, unit, multiply by, added up over the day
        return [
            (.steps, .stepCount, .count(), 1, true), (.distance, .distanceWalkingRunning, .meterUnit(with: .kilo), 1, true), (.flights, .flightsClimbed, .count(), 1, true),
            (.activeEnergy, .activeEnergyBurned, .kilocalorie(), 1, true), (.restingEnergy, .basalEnergyBurned, .kilocalorie(), 1, true), (.exerciseMinutes, .appleExerciseTime, .minute(), 1, true), (.standMinutes, .appleStandTime, .minute(), 1, true),
            (.pushes, .pushCount, .count(), 1, true), (.wheelchairDistance, .distanceWheelchair, .meterUnit(with: .kilo), 1, true), (.cyclingDistance, .distanceCycling, .meterUnit(with: .kilo), 1, true), (.swimmingDistance, .distanceSwimming, .meterUnit(with: .kilo), 1, true),
            (.restingHeart, .restingHeartRate, bpm, 1, false), (.walkingHeart, .walkingHeartRateAverage, bpm, 1, false), (.bodyTemp, .bodyTemperature, .degreeCelsius(), 1, false), (.basalTemp, .basalBodyTemperature, .degreeCelsius(), 1, false),
            (.fitness, .vo2Max, HKUnit(from: "ml/kg*min"), 1, false), (.heartRecovery, .heartRateRecoveryOneMinute, bpm, 1, false),
            (.weight, .bodyMass, .gramUnit(with: .kilo), 1, false), (.bodyFat, .bodyFatPercentage, .percent(), 100, false), (.leanMass, .leanBodyMass, .gramUnit(with: .kilo), 1, false), (.waist, .waistCircumference, .meterUnit(with: .centi), 1, false),
            (.glucose, .bloodGlucose, HKUnit(from: "mg/dL"), 1, false),
            (.energyIn, .dietaryEnergyConsumed, .kilocalorie(), 1, true), (.protein, .dietaryProtein, g, 1, true), (.carbs, .dietaryCarbohydrates, g, 1, true), (.fat, .dietaryFatTotal, g, 1, true), (.fiber, .dietaryFiber, g, 1, true), (.sugar, .dietarySugar, g, 1, true), (.sodium, .dietarySodium, mg, 1, true),
            (.water, .dietaryWater, .literUnit(with: .milli), 1, true), (.caffeine, .dietaryCaffeine, mg, 1, true), (.alcohol, .numberOfAlcoholicBeverages, .count(), 1, true),
            (.walkingSpeed, .walkingSpeed, .meter().unitDivided(by: .second()), 3.6, false), (.stepLength, .walkingStepLength, .meterUnit(with: .centi), 1, false), (.asymmetry, .walkingAsymmetryPercentage, .percent(), 100, false), (.doubleSupport, .walkingDoubleSupportPercentage, .percent(), 100, false), (.steadiness, .appleWalkingSteadiness, .percent(), 100, false),
            (.sixMinuteWalk, .sixMinuteWalkTestDistance, .meter(), 1, false), (.stairsUp, .stairAscentSpeed, .meter().unitDivided(by: .second()), 1, false), (.stairsDown, .stairDescentSpeed, .meter().unitDivided(by: .second()), 1, false),
            (.daylight, .timeInDaylight, .minute(), 1, true), (.noise, .environmentalAudioExposure, .decibelAWeightedSoundPressureLevel(), 1, false), (.headphones, .headphoneAudioExposure, .decibelAWeightedSoundPressureLevel(), 1, false)
        ]
    }()
    /// Which daily values belong to which subject.
    nonisolated static func subject(_ m: Metric) -> Topic {
        switch m {
        case .steps, .distance, .flights, .standMinutes, .pushes, .wheelchairDistance, .walkingSpeed, .stepLength, .asymmetry, .doubleSupport, .steadiness, .sixMinuteWalk, .stairsUp, .stairsDown, .daylight, .noise, .headphones: .movement
        case .activeEnergy, .restingEnergy, .exerciseMinutes, .cyclingDistance, .swimmingDistance, .fitness, .heartRecovery: .training
        case .weight, .bodyFat, .leanMass, .waist: .weight
        case .energyIn, .protein, .carbs, .fat, .fiber, .sugar, .sodium, .water, .caffeine, .alcohol, .glucose: .food
        case .basalTemp: .cycle
        case .mindful: .energy
        default: .heart
        }
    }
    nonisolated static func readTypes(_ follows: Set<Topic>) -> Set<HKObjectType> {
        var s: Set<HKObjectType> = []
        for (m, id, _, _, _) in units where follows.contains(subject(m)) { s.insert(HKQuantityType(id)) }
        if follows.contains(.sleep) { s.formUnion([HKCategoryType(.sleepAnalysis), HKQuantityType(.respiratoryRate), HKQuantityType(.oxygenSaturation), HKQuantityType(.appleSleepingWristTemperature)]) }
        if follows.contains(.heart) || follows.contains(.energy) || follows.contains(.training) { s.formUnion([HKQuantityType(.heartRate)]) }
        if follows.contains(.heart) { s.formUnion([HKQuantityType(.heartRateVariabilitySDNN), HKSeriesType.heartbeat(), HKObjectType.electrocardiogramType()]) }
        #if compiler(>=6.4)
        if follows.contains(.heart), #available(iOS 27, *) { s.insert(HKQuantityType(.heartRateVariabilityRMSSD)) }
        #endif
        if follows.contains(.training) { s.insert(HKObjectType.workoutType()) }
        if follows.contains(.energy) { s.insert(HKCategoryType(.mindfulSession)) }
        if follows.contains(.pressure) { s.formUnion([HKQuantityType(.bloodPressureSystolic), HKQuantityType(.bloodPressureDiastolic)]) }
        if follows.contains(.cycle) { s.formUnion([HKCategoryType(.menstrualFlow), HKCategoryType(.intermenstrualBleeding)]) }
        return s
    }
    nonisolated static var profileTypes: Set<HKObjectType> { [HKCharacteristicType(.dateOfBirth), HKCharacteristicType(.biologicalSex), HKQuantityType(.height)] }

    func ask(_ follows: Set<Topic>) async throws { try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: Self.readTypes(follows).union(Self.profileTypes)) }
    /// True when Apple's permission sheet would still have something to ask.
    func shouldAsk(_ follows: Set<Topic>) async -> Bool { (try? await store.statusForAuthorizationRequest(toShare: [], read: Self.readTypes(follows))) == .shouldRequest }

    func profile() async -> Profile {
        var p = Profile()
        p.birthYear = try? store.dateOfBirthComponents().year
        if let s = try? store.biologicalSex().biologicalSex { p.sex = s == .female ? .female : s == .male ? .male : .unsaid }
        let d = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.height))], sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        p.height = (try? await d.result(for: store))?.first?.quantity.doubleValue(for: .meterUnit(with: .centi)).rounded()
        return p
    }

    // MARK: Reading

    /// First time: up to five years of days and 100 days of detail. After that only the last ten days are read again, because watches can send old data late.
    func read(into old: Dataset, follows: Set<Topic>, now: Date, progress: @escaping @MainActor @Sendable (Double, String) -> Void) async throws -> Dataset {
        var d = old
        let today = Day(now, cal), fresh = old.isEmpty
        let from = fresh ? today - 1826 : max(today - 1826, min(today - 10, old.readAt.map { Day($0, cal) - 10 } ?? today - 10))
        let detail = max(from, today - 100)
        for k in d.days.keys where k >= from { d.days[k] = nil }
        for k in d.heart.keys where k >= detail || k < today - 100 { d.heart[k] = nil }
        d.sleep.removeAll { Day($0.end, cal) >= from }; d.workouts.removeAll { Day($0.start, cal) >= from }; d.pressure.removeAll { Day($0.at, cal) >= from }; d.flow = d.flow.filter { $0.key < from }

        let list = Self.units.filter { follows.contains(Self.subject($0.0)) }
        for (i, u) in list.enumerated() {
            if i % 6 == 0 { await progress(0.05 + 0.4 * Double(i) / Double(list.count), "Reading your days") }
            for (day, v) in try await daily(HKQuantityType(u.1), u.2, from, now, sum: u.4) { d.set(u.0, day, v * u.3) }
        }
        if follows.contains(.energy) {
            for s in try await categories(.mindfulSession, from, now) { let k = Day(s.startDate, cal); d.set(.mindful, k, (d[.mindful, k] ?? 0) + s.endDate.timeIntervalSince(s.startDate) / 60) }
        }
        await progress(0.5, "Reading your nights")
        if follows.contains(.sleep) {
            let raw = try await categories(.sleepAnalysis, from - 1, now).compactMap(Self.raw)
            d.sleep += SleepBuilder.sessions(raw).filter { Day($0.end, cal) >= from }
            d.sleep.sort { $0.start < $1.start }
        }
        let book = SleepBook(d.sleep, cal)
        if follows.contains(.sleep) || follows.contains(.heart) { try await overnight(&d, book, from, now, follows) }
        await progress(0.7, "Reading your workouts")
        if follows.contains(.training) { d.workouts += try await workouts(from, now); d.workouts.sort { $0.start < $1.start } }
        await progress(0.85, "Reading your heart rate")
        if follows.contains(.heart) || follows.contains(.energy) { try await detailHeart(&d, detail, now) }
        if follows.contains(.heart) { d.recordings = try await recordings(); d.beats = try await beats(today - 14, now) }
        if follows.contains(.pressure) { d.pressure += try await pressure(from, now); d.pressure.sort { $0.at < $1.at } }
        if follows.contains(.cycle) {
            for s in try await categories(.menstrualFlow, from, now) {
                let f: Flow = switch HKCategoryValueVaginalBleeding(rawValue: s.value) { case .light: .light; case .medium: .medium; case .heavy: .heavy; case .some(HKCategoryValueVaginalBleeding.none): Flow.none; default: .some }
                for k in days(Day(s.startDate, cal), Day(s.endDate, cal)) { d.flow[k] = f }
            }
            for s in try await categories(.intermenstrualBleeding, from, now) { let k = Day(s.startDate, cal); if d.flow[k] == nil { d.flow[k] = .spotting } }
        }
        d.sources = await sources(follows, today, now)
        d.readAt = now
        await progress(1, "Done")
        return d
    }

    /// Health joins overlapping sources by itself here, so steps from a phone and a watch are not counted twice.
    private func daily(_ t: HKQuantityType, _ unit: HKUnit, _ from: Day, _ now: Date, sum: Bool) async throws -> [(Day, Double)] {
        let start = from.date(cal), q = HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: t, predicate: HKQuery.predicateForSamples(withStart: start, end: now)), options: sum ? .cumulativeSum : .discreteAverage, anchorDate: start, intervalComponents: DateComponents(day: 1))
        guard let r = try await quiet({ try await q.result(for: self.store) }) else { return [] }
        return r.statistics().compactMap { s in (sum ? s.sumQuantity() : s.averageQuantity()).map { (Day(s.startDate.addingTimeInterval(3600), cal), $0.doubleValue(for: unit)) } }
    }
    /// A subject that was not allowed, or has nothing, is simply empty. Other errors are passed on.
    private func quiet<T>(_ f: () async throws -> T) async throws -> T? {
        do { return try await f() } catch let e as HKError where [.errorNoData, .errorAuthorizationDenied, .errorAuthorizationNotDetermined, .errorRequiredAuthorizationDenied].contains(e.code) { return nil }
    }
    private func categories(_ id: HKCategoryTypeIdentifier, _ from: Day, _ now: Date) async throws -> [HKCategorySample] {
        try await quiet { try await HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(id), predicate: HKQuery.predicateForSamples(withStart: from.date(self.cal), end: now))], sortDescriptors: [SortDescriptor(\.startDate)]).result(for: self.store) } ?? []
    }
    private func quantities(_ id: HKQuantityTypeIdentifier, _ a: Date, _ b: Date) async throws -> [HKQuantitySample] {
        try await quiet { try await HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: a, end: b))], sortDescriptors: [SortDescriptor(\.startDate)]).result(for: self.store) } ?? []
    }
    private static func raw(_ s: HKCategorySample) -> RawSleep? {
        let k: RawSleep.Kind
        switch HKCategoryValueSleepAnalysis(rawValue: s.value) {
        case .inBed: k = .inBed; case .awake: k = .awake; case .asleepREM: k = .rem; case .asleepCore: k = .light; case .asleepDeep: k = .deep; case .asleepUnspecified: k = .asleep; default: return nil
        }
        let z = (s.metadata?[HKMetadataKeyTimeZone] as? String).flatMap(TimeZone.init(identifier:))?.secondsFromGMT(for: s.endDate)
        return .init(k, s.startDate, s.endDate, source: s.sourceRevision.source.bundleIdentifier + (s.device?.name ?? ""), zone: z)
    }

    /// Averages of what was measured while asleep, filed under the morning.
    private func overnight(_ d: inout Dataset, _ book: SleepBook, _ from: Day, _ now: Date, _ follows: Set<Topic>) async throws {
        let nights = book.nights.values.filter { $0.day >= from }.sorted { $0.day < $1.day }
        guard let a = nights.first?.main.start else { return }
        func average(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ m: Metric, by k: Double = 1, wide: Bool = false) async throws {
            let s = try await quantities(id, a.addingTimeInterval(-3600), now)
            var i = 0
            for n in nights {
                let lo = wide ? n.main.start.addingTimeInterval(-6 * 3600) : n.main.start, hi = wide ? n.main.end.addingTimeInterval(3 * 3600) : n.main.end
                while i < s.count, s[i].endDate < lo { i += 1 }
                var j = i, v: [Double] = []
                while j < s.count, s[j].startDate <= hi { v.append(s[j].quantity.doubleValue(for: unit) * k); j += 1 }
                if !v.isEmpty { d.set(m, n.day, Stats.mean(v)) }
            }
        }
        let bpm = HKUnit.count().unitDivided(by: .minute())
        if follows.contains(.sleep) {
            try await average(.respiratoryRate, bpm, .breathing); try await average(.oxygenSaturation, .percent(), .oxygen, by: 100)
            try await average(.appleSleepingWristTemperature, .degreeCelsius(), .wristTemp, wide: true)
        }
        if follows.contains(.heart) {
            try await average(.heartRateVariabilitySDNN, .secondUnit(with: .milli), .variation)
            #if compiler(>=6.4)
            if #available(iOS 27, *) { try await average(.heartRateVariabilityRMSSD, .secondUnit(with: .milli), .variationRMSSD) }
            #endif
            // Heart rate can be every five seconds, so Health averages it before it gets here.
            for n in nights {
                let q = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(.heartRate), predicate: HKQuery.predicateForSamples(withStart: n.main.start, end: n.main.end)), options: .discreteAverage)
                if let v = try await quiet({ try await q.result(for: self.store) })??.averageQuantity()?.doubleValue(for: bpm) { d.set(.sleepingHeart, n.day, (v * 10).rounded() / 10) }
            }
        }
    }

    private func detailHeart(_ d: inout Dataset, _ from: Day, _ now: Date) async throws {
        let start = from.date(cal), p = HKQuery.predicateForSamples(withStart: start, end: now), bpm = HKUnit.count().unitDivided(by: .minute()), five = DateComponents(minute: 5)
        let h = try await quiet { try await HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(.heartRate), predicate: p), options: [.discreteAverage, .discreteMin, .discreteMax], anchorDate: start, intervalComponents: five).result(for: self.store) }
        for s in h?.statistics() ?? [] {
            guard let v = s.averageQuantity()?.doubleValue(for: bpm) else { continue }
            let k = Day(s.startDate, cal), m = cal.minuteOfDay(s.startDate), c = { (x: Double) in UInt8(min(250, max(1, x.rounded()))) }
            var x = d.heart[k] ?? DayHeart()
            x.bins[min(287, m / 5)] = c(v)
            let lo = c(s.minimumQuantity()?.doubleValue(for: bpm) ?? v), hi = c(s.maximumQuantity()?.doubleValue(for: bpm) ?? v)
            x.low[m / 60] = x.low[m / 60] == 0 ? lo : min(x.low[m / 60], lo); x.high[m / 60] = max(x.high[m / 60], hi)
            d.heart[k] = x
        }
        let s = try await quiet { try await HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: p), options: .cumulativeSum, anchorDate: start, intervalComponents: five).result(for: self.store) }
        for q in s?.statistics() ?? [] {
            guard let v = q.sumQuantity()?.doubleValue(for: .count()) else { continue }
            let k = Day(q.startDate, cal)
            var x = d.heart[k] ?? DayHeart()
            x.steps[min(287, cal.minuteOfDay(q.startDate) / 5)] = UInt16(min(60_000, max(0, v))); d.heart[k] = x
        }
    }

    nonisolated static func activity(_ t: HKWorkoutActivityType) -> Activity {
        switch t {
        case .walking: .walk; case .running: .run; case .hiking: .hike; case .cycling: .cycle; case .swimming: .swim; case .traditionalStrengthTraining: .strength; case .functionalStrengthTraining, .coreTraining: .functional
        case .highIntensityIntervalTraining: .intervals; case .yoga: .yoga; case .pilates: .pilates; case .rowing: .row; case .stairClimbing, .stairs, .stepTraining: .stairs; case .cardioDance, .socialDance: .dance; case .boxing, .kickboxing: .boxing; case .elliptical: .elliptical
        case .wheelchairWalkPace, .wheelchairRunPace: .wheelchair
        case .tennis, .soccer, .basketball, .badminton, .volleyball, .baseball, .golf, .pickleball, .tableTennis, .squash, .hockey, .rugby, .cricket, .americanFootball: .sport
        default: .other
        }
    }
    private func workouts(_ from: Day, _ now: Date) async throws -> [Workout] {
        let list = try await quiet { try await HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForSamples(withStart: from.date(self.cal), end: now))], sortDescriptors: [SortDescriptor(\.startDate)]).result(for: self.store) } ?? []
        var out: [Workout] = []
        for w in list { out.append(try await convert(w)) }
        return out
    }
    private func convert(_ w: HKWorkout) async throws -> Workout {
        let bpm = HKUnit.count().unitDivided(by: .minute()), a = Self.activity(w.workoutActivityType), mins = w.duration / 60
        func sum(_ i: HKQuantityTypeIdentifier, _ u: HKUnit) -> Double? { w.statistics(for: HKQuantityType(i))?.sumQuantity()?.doubleValue(for: u) }
        func mean(_ i: HKQuantityTypeIdentifier, _ u: HKUnit) -> Double? { w.statistics(for: HKQuantityType(i))?.averageQuantity()?.doubleValue(for: u) }
        let far: HKQuantityTypeIdentifier = a == .cycle ? .distanceCycling : a == .swim ? .distanceSwimming : a == .wheelchair ? .distanceWheelchair : .distanceWalkingRunning
        var x = Workout(id: w.uuid, activity: a, start: w.startDate, minutes: mins, km: sum(far, .meterUnit(with: .kilo)).flatMap { $0 > 0.02 ? $0 : nil }, kcal: sum(.activeEnergyBurned, .kilocalorie()), climb: (w.metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for: .meter()), source: w.sourceRevision.source.name)
        x.end = w.endDate
        // About 60 to 120 points are enough to draw and to calculate.
        let step = max(15, (w.endDate.timeIntervalSince(w.startDate) / 100 / 15).rounded(.up) * 15), p = HKQuery.predicateForObjects(from: w), n = max(1, Int((w.endDate.timeIntervalSince(w.startDate) / step).rounded(.up)))
        x.step = step
        let inside = HKQuery.predicateForSamples(withStart: w.startDate, end: w.endDate)
        if let h = try await quiet({ try await HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(.heartRate), predicate: inside), options: .discreteAverage, anchorDate: w.startDate, intervalComponents: DateComponents(second: Int(step))).result(for: self.store) }) {
            var v = Array(repeating: 0.0, count: n)
            for s in h.statistics() { let i = Int(s.startDate.timeIntervalSince(w.startDate) / step); if v.indices.contains(i) { v[i] = s.averageQuantity()?.doubleValue(for: bpm).rounded() ?? 0 } }
            if v.contains(where: { $0 > 0 }) { x.heart = v }
        }
        if x.km != nil, [.run, .walk, .hike].contains(a), let h = try await quiet({ try await HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(far), predicate: p), options: .cumulativeSum, anchorDate: w.startDate, intervalComponents: DateComponents(second: Int(step))).result(for: self.store) }) {
            var v = Array(repeating: 0.0, count: n)
            for s in h.statistics() { let i = Int(s.startDate.timeIntervalSince(w.startDate) / step), k = s.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo)) ?? 0; if v.indices.contains(i), k > 0 { let q = step / 60 / k; v[i] = q < 30 ? q : 0 } }
            if v.contains(where: { $0 > 0 }) { x.pace = v }
        }
        if a == .run {
            x.power = mean(.runningPower, .watt()); x.stride = mean(.runningStrideLength, .meter()); x.contact = mean(.runningGroundContactTime, .secondUnit(with: .milli)); x.bounce = mean(.runningVerticalOscillation, .meterUnit(with: .centi))
            if let s = sum(.stepCount, .count()), mins > 1 { x.cadence = s / mins }
        }
        if a == .cycle { x.power = mean(.cyclingPower, .watt()); x.cadence = mean(.cyclingCadence, bpm) }
        return x
    }

    private func recordings() async throws -> [HeartRecording] {
        let list = try await quiet { try await HKSampleQueryDescriptor(predicates: [.electrocardiogram()], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 12).result(for: self.store) } ?? []
        var out: [HeartRecording] = []
        for e in list {
            let result = switch e.classification { case .sinusRhythm: "sinus rhythm"; case .atrialFibrillation: "atrial fibrillation"; case .inconclusiveLowHeartRate: "inconclusive, low heart rate"; case .inconclusiveHighHeartRate: "inconclusive, high heart rate"; case .inconclusivePoorReading: "inconclusive, poor recording"; case .inconclusiveOther: "inconclusive"; default: "no result" }
            let rate = e.samplingFrequency?.doubleValue(for: .hertz()) ?? 512, skip = max(1, Int(rate / 128))
            var wave: [Float] = [], i = 0
            for try await m in HKElectrocardiogramQueryDescriptor(e).results(for: store) {
                if i % skip == 0, let v = m.quantity(for: .appleWatchSimilarToLeadI)?.doubleValue(for: .voltUnit(with: .milli)) { wave.append(Float(v)) }
                i += 1
                if wave.count >= 1280 { break }
            }
            out.append(.init(id: e.uuid, at: e.startDate, average: e.averageHeartRate?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())), result: result, wave: wave, rate: rate / Double(skip)))
        }
        return out
    }
    private func beats(_ from: Day, _ now: Date) async throws -> [BeatSeries] {
        let list = try await quiet { try await HKSampleQueryDescriptor(predicates: [.heartbeatSeries(HKQuery.predicateForSamples(withStart: from.date(self.cal), end: now))], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 60).result(for: self.store) } ?? []
        var out: [BeatSeries] = []
        for s in list {
            var gaps: [Double] = [], last: TimeInterval?
            for try await b in HKHeartbeatSeriesQueryDescriptor(s).results(for: store) { if let l = last, !b.precededByGap { gaps.append((b.timeIntervalSinceStart - l) * 1000) }; last = b.timeIntervalSinceStart }
            if gaps.count >= 20 { out.append(.init(at: s.startDate, gaps: gaps, source: s.sourceRevision.source.name)) }
        }
        return out
    }
    private func pressure(_ from: Day, _ now: Date) async throws -> [Pressure] {
        let mm = HKUnit.millimeterOfMercury(), p = HKQuery.predicateForSamples(withStart: from.date(cal), end: now)
        return try await withCheckedThrowingContinuation { c in
            store.execute(HKSampleQuery(sampleType: HKCorrelationType(.bloodPressure), predicate: p, limit: 2000, sortDescriptors: nil) { _, r, e in
                if let e = e as? HKError, ![.errorNoData, .errorAuthorizationDenied, .errorAuthorizationNotDetermined].contains(e.code) { c.resume(throwing: e); return }
                c.resume(returning: (r as? [HKCorrelation] ?? []).compactMap { x in
                    guard let u = (x.objects(for: HKQuantityType(.bloodPressureSystolic)).first as? HKQuantitySample)?.quantity.doubleValue(for: mm), let l = (x.objects(for: HKQuantityType(.bloodPressureDiastolic)).first as? HKQuantitySample)?.quantity.doubleValue(for: mm) else { return nil }
                    return Pressure(at: x.startDate, upper: u, lower: l, source: x.sourceRevision.source.name)
                })
            })
        }
    }
    private func sources(_ follows: Set<Topic>, _ today: Day, _ now: Date) async -> [SourceInfo] {
        var o: [String: SourceInfo] = [:]
        for (id, name) in [(HKQuantityTypeIdentifier.heartRate, "Heart rate"), (.stepCount, "Steps"), (.bodyMass, "Weight"), (.dietaryEnergyConsumed, "Food"), (.heartRateVariabilitySDNN, "Heartbeat variation"), (.respiratoryRate, "Breathing asleep")] {
            guard let s = try? await HKSourceQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: (today - 30).date(cal), end: now))).result(for: store) else { continue }
            for x in s { var i = o[x.name] ?? .init(name: x.name, device: nil, kinds: [], first: today - 30, last: today, count: 0); i.kinds.insert(name); o[x.name] = i }
        }
        return o.values.sorted { $0.kinds.count > $1.kinds.count }
    }

    // MARK: Staying up to date

    func observe(_ changed: @escaping @Sendable () async -> Void) async {
        guard watching.isEmpty, Self.available else { return }
        for t in [HKCategoryType(.sleepAnalysis), HKObjectType.workoutType()] as [HKSampleType] {
            let q = HKObserverQuery(sampleType: t, predicate: nil) { _, done, _ in Task { await changed(); done() } }
            store.execute(q); watching.append(q)
            try? await store.enableBackgroundDelivery(for: t, frequency: .hourly)
        }
    }
    func stop() async { for q in watching { store.stop(q) }; watching = []; try? await store.disableAllBackgroundDelivery() }

    // MARK: Writing, only when the person asked for it

    func save(_ m: Metric, _ v: Double, _ at: Date) async throws {
        guard let u = Self.units.first(where: { $0.0 == m }) else { return }
        let t = HKQuantityType(u.1)
        try await store.requestAuthorization(toShare: [t], read: [])
        try await store.save(HKQuantitySample(type: t, quantity: .init(unit: u.2, doubleValue: v / u.3), start: at, end: at))
    }
    func savePressure(_ p: Pressure) async throws {
        let mm = HKUnit.millimeterOfMercury(), a = HKQuantityType(.bloodPressureSystolic), b = HKQuantityType(.bloodPressureDiastolic)
        try await store.requestAuthorization(toShare: [a, b], read: [])
        try await store.save(HKCorrelation(type: HKCorrelationType(.bloodPressure), start: p.at, end: p.at, objects: [HKQuantitySample(type: a, quantity: .init(unit: mm, doubleValue: p.upper), start: p.at, end: p.at), HKQuantitySample(type: b, quantity: .init(unit: mm, doubleValue: p.lower), start: p.at, end: p.at)]))
    }
    func saveMindful(_ a: Date, _ b: Date) async throws {
        let t = HKCategoryType(.mindfulSession)
        try await store.requestAuthorization(toShare: [t], read: [])
        try await store.save(HKCategorySample(type: t, value: HKCategoryValue.notApplicable.rawValue, start: a, end: b))
    }
}
