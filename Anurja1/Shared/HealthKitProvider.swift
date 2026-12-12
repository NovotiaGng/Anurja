import AnurjaKit
import Foundation
import HealthKit

/// Apple Health behind `HealthDataProvider` (spec 9.1, 10.4, 11.3, 11.4).
/// Used by the iPhone app and the watch app.
final class HealthKitProvider: HealthDataProvider, @unchecked Sendable {
    // @unchecked: HKHealthStore is thread-safe and the only stored property.
    private let store = HKHealthStore()

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    // MARK: Types

    static func quantityType(_ kind: VitalKind) -> HKQuantityType? {
        let identifier: HKQuantityTypeIdentifier? = switch kind {
        case .heartRate: .heartRate
        case .restingHeartRate: .restingHeartRate
        case .heartRateVariability: .heartRateVariabilitySDNN
        case .bloodPressureSystolic: .bloodPressureSystolic
        case .bloodPressureDiastolic: .bloodPressureDiastolic
        case .bloodGlucose: .bloodGlucose
        case .respiratoryRate: .respiratoryRate
        case .vo2Max: .vo2Max
        case .wristTemperature: .appleSleepingWristTemperature
        case .bloodOxygen: .oxygenSaturation
        case .bodyWeight: .bodyMass
        case .steps: .stepCount
        case .activeEnergy: .activeEnergyBurned
        case .sleep: nil
        }
        return identifier.map { HKQuantityType($0) }
    }

    /// Converts to the unit `VitalKind.unit` names.
    static func unit(_ kind: VitalKind) -> HKUnit {
        switch kind {
        case .heartRate, .restingHeartRate, .respiratoryRate: .count().unitDivided(by: .minute())
        case .heartRateVariability: .secondUnit(with: .milli)
        case .bloodPressureSystolic, .bloodPressureDiastolic: .millimeterOfMercury()
        case .bloodGlucose: HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci))
        case .vo2Max: HKUnit.literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        case .wristTemperature: .degreeCelsius()
        case .bloodOxygen: .percent()
        case .bodyWeight: .gramUnit(with: .kilo)
        case .steps: .count()
        case .activeEnergy: .kilocalorie()
        case .sleep: .hour()
        }
    }

    private static let sleepType = HKCategoryType(.sleepAnalysis)

    private static var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = Set(VitalKind.allCases.compactMap(quantityType))
        types.insert(sleepType)
        types.insert(HKObjectType.workoutType())
        types.insert(HKQuantityType(.appleExerciseTime))
        types.insert(HKQuantityType(.distanceWalkingRunning))
        return types
    }

    private static var shareTypes: Set<HKSampleType> {
        [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling),
         HKQuantityType(.distanceSwimming), HKQuantityType(.dietaryEnergyConsumed), HKQuantityType(.dietaryProtein),
         HKQuantityType(.dietaryCarbohydrates), HKQuantityType(.dietaryFatTotal), HKQuantityType(.dietaryWater)]
    }

    // MARK: HealthDataProvider

    /// Health never says whether reading was allowed; this returns false
    /// only when the request itself failed.
    func requestAuthorization() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
            return true
        } catch {
            return false
        }
    }

    func samples(_ kind: VitalKind, from start: Date, to end: Date) async -> [VitalSample] {
        guard isAvailable else { return [] }
        if kind == .sleep { return await nightlySleep(from: start, to: end) }
        guard let type = Self.quantityType(kind) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        if kind == .steps || kind == .activeEnergy {
            return await dailySums(type, kind: kind, from: start, to: end)
        }
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: type, predicate: predicate)], sortDescriptors: [SortDescriptor(\.startDate)])
        guard let results = try? await descriptor.result(for: store) else { return [] }
        let unit = Self.unit(kind)
        let scale = kind == .bloodOxygen ? 100.0 : 1.0
        return results.map {
            VitalSample(kind: kind, value: $0.quantity.doubleValue(for: unit) * scale, date: $0.startDate, sourceID: $0.sourceRevision.source.bundleIdentifier)
        }
    }

    func lastNightSleep() async -> SleepSummary? {
        let now = Date()
        let start = Calendar.current.date(byAdding: .hour, value: -18, to: Calendar.current.startOfDay(for: now)) ?? now
        return await sleepSegments(from: start, to: now).summary
    }

    func activity(on day: Date) async -> ActivitySummary? {
        guard isAvailable, let interval = Calendar.current.dateInterval(of: .day, for: day) else { return nil }
        async let steps = sum(HKQuantityType(.stepCount), unit: .count(), in: interval)
        async let energy = sum(HKQuantityType(.activeEnergyBurned), unit: .kilocalorie(), in: interval)
        async let minutes = sum(HKQuantityType(.appleExerciseTime), unit: .minute(), in: interval)
        let (s, e, m) = await (steps, energy, minutes)
        guard s != nil || e != nil || m != nil else { return nil }
        return ActivitySummary(steps: Int(s ?? 0), activeEnergyKilocalories: e ?? 0, activeMinutes: Int(m ?? 0))
    }

    /// Saves once per Anurja workout ID: the ID is stored as Health's
    /// external UUID and checked first (spec 10.4 "never create duplicates").
    func save(_ workout: Workout) async -> Bool {
        guard isAvailable, workout.sourceID == nil else { return false }
        if await exists(externalID: workout.id.uuidString, type: .workoutType()) { return true }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = Self.activityType(for: workout)
        if workout.mode == .poolLaps {
            configuration.swimmingLocationType = .pool
            configuration.lapLength = workout.poolLengthMetres.map { HKQuantity(unit: .meter(), doubleValue: $0) }
        }
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: workout.start)
            var samples: [HKSample] = []
            if let energy = workout.activeEnergyKilocalories, energy > 0 {
                samples.append(HKQuantitySample(type: HKQuantityType(.activeEnergyBurned), quantity: HKQuantity(unit: .kilocalorie(), doubleValue: energy), start: workout.start, end: workout.end))
            }
            if let distance = workout.totalDistanceMetres, distance > 0, let type = Self.distanceType(for: configuration.activityType) {
                samples.append(HKQuantitySample(type: type, quantity: HKQuantity(unit: .meter(), doubleValue: distance), start: workout.start, end: workout.end))
            }
            if !samples.isEmpty { try await builder.addSamples(samples) }
            var metadata: [String: Any] = [HKMetadataKeyExternalUUID: workout.id.uuidString,
                                           HKMetadataKeyTimeZone: workout.timeZoneID]
            if let sport = workout.sportID { metadata["AnurjaSport"] = sport }
            if let temperature = workout.roomTemperatureCelsius { metadata[HKMetadataKeyWeatherTemperature] = HKQuantity(unit: .degreeCelsius(), doubleValue: temperature) }
            if let humidity = workout.roomHumidityPercent { metadata[HKMetadataKeyWeatherHumidity] = HKQuantity(unit: .percent(), doubleValue: humidity / 100) }
            try await builder.addMetadata(metadata)
            try await builder.endCollection(at: workout.end)
            return try await builder.finishWorkout() != nil
        } catch {
            builder.discardWorkout()
            return false
        }
    }

    func save(_ meal: MealEntry) async -> Bool {
        let parts: [(HKQuantityTypeIdentifier, HKUnit, Double)] = [
            (.dietaryEnergyConsumed, .kilocalorie(), meal.kcal), (.dietaryProtein, .gram(), meal.protein),
            (.dietaryCarbohydrates, .gram(), meal.carbs), (.dietaryFatTotal, .gram(), meal.fat)
        ]
        let metadata: [String: Any] = [HKMetadataKeyExternalUUID: meal.id.uuidString, HKMetadataKeyFoodType: meal.name]
        let samples = parts.filter { $0.2 > 0 }.map {
            HKQuantitySample(type: HKQuantityType($0.0), quantity: HKQuantity(unit: $0.1, doubleValue: $0.2), start: meal.date, end: meal.date, metadata: metadata)
        }
        return await saveOnce(samples, externalID: meal.id.uuidString, type: HKQuantityType(.dietaryEnergyConsumed))
    }

    func save(_ water: WaterEntry) async -> Bool {
        let sample = HKQuantitySample(type: HKQuantityType(.dietaryWater), quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: Double(water.millilitres)),
                                      start: water.date, end: water.date, metadata: [HKMetadataKeyExternalUUID: water.id.uuidString])
        return await saveOnce([sample], externalID: water.id.uuidString, type: HKQuantityType(.dietaryWater))
    }

    /// Background delivery for the readiness signals (needs the HealthKit
    /// background-delivery entitlement on iOS).
    func observeChanges(_ handler: @escaping @Sendable () -> Void) {
        guard isAvailable else { return }
        let types: [HKSampleType] = [Self.sleepType, HKQuantityType(.heartRateVariabilitySDNN), HKQuantityType(.restingHeartRate), HKObjectType.workoutType()]
        for type in types {
            let query = HKObserverQuery(sampleType: type, predicate: nil) { _, completion, error in
                if error == nil { handler() }
                completion()
            }
            store.execute(query)
            #if os(iOS)
            store.enableBackgroundDelivery(for: type, frequency: .hourly) { _, _ in }
            #endif
        }
    }

    // MARK: Workout types (spec 10.6)

    static func activityType(for workout: Workout) -> HKWorkoutActivityType {
        switch workout.sportID {
        case "athletics_sprints", "athletics_jumps", "athletics_throws": return .trackAndField
        case "athletics_middle": return .running
        case "archery": return .archery
        case "badminton": return .badminton
        case "basketball": return .basketball
        case "cricket": return .cricket
        case "cycling": return .cycling
        case "swimming": return .swimming
        case "volleyball": return .volleyball
        case "yoga": return .yoga
        case "football": return .soccer
        case "karate", "silambam": return .martialArts
        case "kickboxing": return .kickboxing
        case "powerlifting": return .traditionalStrengthTraining
        case "rope_skipping": return .jumpRope
        case "equestrian": return .equestrianSports
        case "diving": return .other
        case "chess": return .mindAndBody
        default: break
        }
        switch workout.trainingType {
        case .strength, .power, .hypertrophy, .muscularEndurance: return .traditionalStrengthTraining
        case .functional, .calisthenics, .fatLoss, .returnToTraining, .olderAdult: return .functionalStrengthTraining
        case .hiit: return .highIntensityIntervalTraining
        case .aerobicEndurance: return .mixedCardio
        case .speedAgility, .plyometrics: return .crossTraining
        case .mobility: return .flexibility
        case .coreStability: return .coreTraining
        case .mindBody: return .mindAndBody
        case nil: return workout.mode == .setsRepsLoad ? .traditionalStrengthTraining : .other
        }
    }

    private static func distanceType(for activity: HKWorkoutActivityType) -> HKQuantityType? {
        switch activity {
        case .cycling: HKQuantityType(.distanceCycling)
        case .swimming: HKQuantityType(.distanceSwimming)
        case .running, .trackAndField, .soccer, .walking: HKQuantityType(.distanceWalkingRunning)
        default: nil
        }
    }

    // MARK: Helpers

    private func exists(externalID: String, type: HKSampleType) async -> Bool {
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: [externalID])
        let descriptor = HKSampleQueryDescriptor(predicates: [.sample(type: type, predicate: predicate)], sortDescriptors: [], limit: 1)
        return ((try? await descriptor.result(for: store)) ?? []).isEmpty == false
    }

    private func saveOnce(_ samples: [HKSample], externalID: String, type: HKSampleType) async -> Bool {
        guard isAvailable, !samples.isEmpty else { return false }
        if await exists(externalID: externalID, type: type) { return true }
        do {
            try await store.save(samples)
            return true
        } catch {
            return false
        }
    }

    private func sum(_ type: HKQuantityType, unit: HKUnit, in interval: DateInterval) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end)
        let descriptor = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: type, predicate: predicate), options: .cumulativeSum)
        return try? await descriptor.result(for: store)?.sumQuantity()?.doubleValue(for: unit)
    }

    /// Health merges overlapping step and energy samples from several
    /// devices in its statistics, so the sums are not double counted.
    private func dailySums(_ type: HKQuantityType, kind: VitalKind, from start: Date, to end: Date) async -> [VitalSample] {
        let calendar = Calendar.current
        let anchor = calendar.startOfDay(for: start)
        let predicate = HKQuery.predicateForSamples(withStart: anchor, end: end)
        let descriptor = HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: type, predicate: predicate), options: .cumulativeSum,
                                                               anchorDate: anchor, intervalComponents: DateComponents(day: 1))
        guard let collection = try? await descriptor.result(for: store) else { return [] }
        let unit = Self.unit(kind)
        return collection.statistics().compactMap { statistics in
            statistics.sumQuantity().map { VitalSample(kind: kind, value: $0.doubleValue(for: unit), date: statistics.startDate, sourceID: "health") }
        }
    }

    private struct SleepNight {
        var asleep: TimeInterval = 0
        var deep: TimeInterval = 0
        var rem: TimeInterval = 0
        var awakenings = 0
        var sawStages = false

        var summary: SleepSummary? {
            guard asleep > 0 else { return nil }
            return SleepSummary(asleepHours: asleep / 3600, deepHours: sawStages ? deep / 3600 : nil, remHours: sawStages ? rem / 3600 : nil, awakenings: awakenings)
        }
    }

    /// Sleep from the source with the most asleep time, so a watch and a ring
    /// recording the same night are not added together (spec 9.3).
    private func sleepSegments(from start: Date, to end: Date) async -> SleepNight {
        guard isAvailable else { return SleepNight() }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.categorySample(type: Self.sleepType, predicate: predicate)], sortDescriptors: [SortDescriptor(\.startDate)])
        guard let samples = try? await descriptor.result(for: store) else { return SleepNight() }
        var bySource: [String: SleepNight] = [:]
        for sample in samples {
            let source = sample.sourceRevision.source.bundleIdentifier
            let length = sample.endDate.timeIntervalSince(sample.startDate)
            var night = bySource[source] ?? SleepNight()
            switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .asleepCore, .asleepUnspecified: night.asleep += length
            case .asleepDeep: night.asleep += length; night.deep += length; night.sawStages = true
            case .asleepREM: night.asleep += length; night.rem += length; night.sawStages = true
            case .awake: night.awakenings += 1
            default: break
            }
            bySource[source] = night
        }
        return bySource.values.max { $0.asleep < $1.asleep } ?? SleepNight()
    }

    /// One sample per night (dated to the morning it ended), in hours.
    private func nightlySleep(from start: Date, to end: Date) async -> [VitalSample] {
        let calendar = Calendar.current
        var results: [VitalSample] = []
        var morning = calendar.startOfDay(for: start)
        while morning <= end {
            let evening = calendar.date(byAdding: .hour, value: -6, to: morning) ?? morning
            let noon = calendar.date(byAdding: .hour, value: 12, to: morning) ?? morning
            if let summary = await sleepSegments(from: evening, to: noon).summary {
                results.append(VitalSample(kind: .sleep, value: summary.asleepHours, date: morning, sourceID: "health"))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: morning) else { break }
            morning = next
        }
        return results
    }
}
