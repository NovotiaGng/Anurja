import AnurjaKit
import Foundation
import HealthKit

/// Apple Health behind `HealthDataProvider` (spec 9.1, 10.4, 11.3, 11.4).
/// Used by the iPhone app and the watch app.
final class HealthKitProvider: HealthDataProvider, @unchecked Sendable {
    // @unchecked: HKHealthStore is thread-safe and the only stored property.
    let store = HKHealthStore()

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    // MARK: Types

    // A flat, exhaustive lookup: one case per kind keeps the compiler checking
    // that every kind is mapped.
    // swiftlint:disable:next cyclomatic_complexity
    static func quantityType(_ kind: VitalKind) -> HKQuantityType? {
        let identifier: HKQuantityTypeIdentifier? =
            switch kind {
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

    // An exhaustive lookup, so the compiler checks every kind is covered.
    // swiftlint:disable cyclomatic_complexity
    /// Converts to the unit `VitalKind.unit` names.
    static func unit(_ kind: VitalKind) -> HKUnit {
        switch kind {
        case .heartRate, .restingHeartRate, .respiratoryRate: .count().unitDivided(by: .minute())
        case .heartRateVariability: .secondUnit(with: .milli)
        case .bloodPressureSystolic, .bloodPressureDiastolic: .millimeterOfMercury()
        case .bloodGlucose: HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci))
        case .vo2Max:
            HKUnit.literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        case .wristTemperature: .degreeCelsius()
        case .bloodOxygen: .percent()
        case .bodyWeight: .gramUnit(with: .kilo)
        case .steps: .count()
        case .activeEnergy: .kilocalorie()
        case .sleep: .hour()
        }
    }
    // swiftlint:enable cyclomatic_complexity

    static let sleepType = HKCategoryType(.sleepAnalysis)

    private static var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = Set(VitalKind.allCases.compactMap(quantityType))
        types.insert(sleepType)
        types.insert(HKObjectType.workoutType())
        types.insert(HKQuantityType(.appleExerciseTime))
        types.insert(HKQuantityType(.distanceWalkingRunning))
        types.insert(HKQuantityType(.height))
        types.insert(HKCharacteristicType(.dateOfBirth))
        types.insert(HKCharacteristicType(.biologicalSex))
        return types
    }

    private static var shareTypes: Set<HKSampleType> {
        [
            HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.distanceCycling),
            HKQuantityType(.distanceSwimming), HKQuantityType(.dietaryEnergyConsumed), HKQuantityType(.dietaryProtein),
            HKQuantityType(.dietaryCarbohydrates), HKQuantityType(.dietaryFatTotal), HKQuantityType(.dietaryWater)
        ]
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
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)])
        guard let results = try? await descriptor.result(for: store) else { return [] }
        let unit = Self.unit(kind)
        let scale = kind == .bloodOxygen ? 100.0 : 1.0
        return results.map {
            VitalSample(
                kind: kind, value: $0.quantity.doubleValue(for: unit) * scale, date: $0.startDate,
                sourceID: $0.sourceRevision.source.bundleIdentifier)
        }
    }

    func bodyDetails() async -> BodyDetails? {
        guard isAvailable, await requestAuthorization() else { return nil }
        var details = BodyDetails()
        details.birthYear = (try? store.dateOfBirthComponents())?.year
        switch (try? store.biologicalSex())?.biologicalSex {
        case .female: details.sex = .female
        case .male: details.sex = .male
        default: break
        }
        details.heightCm = await latest(HKQuantityType(.height), unit: .meterUnit(with: .centi))
        details.weightKg = await latest(HKQuantityType(.bodyMass), unit: .gramUnit(with: .kilo))
        return details.isEmpty ? nil : details
    }

    func latest(_ type: HKQuantityType, unit: HKUnit) async -> Double? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type)], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
            limit: 1)
        return (try? await descriptor.result(for: store))?.first?.quantity.doubleValue(for: unit)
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
        let (stepCount, kilocalories, exercise) = await (steps, energy, minutes)
        guard stepCount != nil || kilocalories != nil || exercise != nil else { return nil }
        return ActivitySummary(
            steps: Int(stepCount ?? 0), activeEnergyKilocalories: kilocalories ?? 0, activeMinutes: Int(exercise ?? 0))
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
                samples.append(
                    HKQuantitySample(
                        type: HKQuantityType(.activeEnergyBurned),
                        quantity: HKQuantity(unit: .kilocalorie(), doubleValue: energy), start: workout.start,
                        end: workout.end))
            }
            if let distance = workout.totalDistanceMetres, distance > 0,
                let type = Self.distanceType(for: configuration.activityType) {
                samples.append(
                    HKQuantitySample(
                        type: type, quantity: HKQuantity(unit: .meter(), doubleValue: distance), start: workout.start,
                        end: workout.end))
            }
            if !samples.isEmpty { try await builder.addSamples(samples) }
            var metadata: [String: Any] = [
                HKMetadataKeyExternalUUID: workout.id.uuidString,
                HKMetadataKeyTimeZone: workout.timeZoneID
            ]
            if let sport = workout.sportID { metadata["AnurjaSport"] = sport }
            if let temperature = workout.roomTemperatureCelsius {
                metadata[HKMetadataKeyWeatherTemperature] = HKQuantity(unit: .degreeCelsius(), doubleValue: temperature)
            }
            if let humidity = workout.roomHumidityPercent {
                metadata[HKMetadataKeyWeatherHumidity] = HKQuantity(unit: .percent(), doubleValue: humidity / 100)
            }
            try await builder.addMetadata(metadata)
            try await builder.endCollection(at: workout.end)
            return try await builder.finishWorkout() != nil
        } catch {
            builder.discardWorkout()
            return false
        }
    }

    func save(_ meal: MealEntry) async -> Bool {
        /// Nothing is saved for a nutrient the food does not have.
        func amount(_ value: Double, _ unit: HKUnit) -> HKQuantity? {
            value > 0 ? HKQuantity(unit: unit, doubleValue: value) : nil
        }
        let amounts: [(HKQuantityTypeIdentifier, HKQuantity?)] = [
            (.dietaryEnergyConsumed, amount(meal.kcal, .kilocalorie())),
            (.dietaryProtein, amount(meal.protein, .gram())),
            (.dietaryCarbohydrates, amount(meal.carbs, .gram())),
            (.dietaryFatTotal, amount(meal.fat, .gram()))
        ]
        let metadata: [String: Any] = [HKMetadataKeyExternalUUID: meal.id.uuidString, HKMetadataKeyFoodType: meal.name]
        let samples = amounts.compactMap { identifier, quantity in
            quantity.map {
                HKQuantitySample(
                    type: HKQuantityType(identifier), quantity: $0, start: meal.date, end: meal.date,
                    metadata: metadata)
            }
        }
        return await saveOnce(samples, externalID: meal.id.uuidString, type: HKQuantityType(.dietaryEnergyConsumed))
    }

    func save(_ water: WaterEntry) async -> Bool {
        let sample = HKQuantitySample(
            type: HKQuantityType(.dietaryWater),
            quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: Double(water.millilitres)),
            start: water.date, end: water.date, metadata: [HKMetadataKeyExternalUUID: water.id.uuidString])
        return await saveOnce([sample], externalID: water.id.uuidString, type: HKQuantityType(.dietaryWater))
    }

    /// Background delivery for the readiness signals (needs the HealthKit
    /// background-delivery entitlement on iOS).
    func observeChanges(_ handler: @escaping @Sendable () -> Void) {
        guard isAvailable else { return }
        let types: [HKSampleType] = [
            Self.sleepType, HKQuantityType(.heartRateVariabilitySDNN), HKQuantityType(.restingHeartRate),
            HKObjectType.workoutType()
        ]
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

    private static let sportActivity: [String: HKWorkoutActivityType] = [
        "athletics_sprints": .trackAndField, "athletics_jumps": .trackAndField, "athletics_throws": .trackAndField,
        "athletics_middle": .running, "archery": .archery, "badminton": .badminton, "basketball": .basketball,
        "cricket": .cricket, "cycling": .cycling, "swimming": .swimming, "volleyball": .volleyball, "yoga": .yoga,
        "football": .soccer, "karate": .martialArts, "silambam": .martialArts, "kickboxing": .kickboxing,
        "powerlifting": .traditionalStrengthTraining, "rope_skipping": .jumpRope, "equestrian": .equestrianSports,
        "diving": .other, "chess": .mindAndBody
    ]

    /// The sport's own activity type when Health has one, else one for the
    /// kind of training.
    static func activityType(for workout: Workout) -> HKWorkoutActivityType {
        if let sport = workout.sportID, let activity = sportActivity[sport] { return activity }
        guard let type = workout.trainingType else {
            return workout.mode == .setsRepsLoad ? .traditionalStrengthTraining : .other
        }
        return activityType(for: type)
    }

    static func activityType(for type: TrainingType) -> HKWorkoutActivityType {
        switch type {
        case .strength, .power, .hypertrophy, .muscularEndurance: .traditionalStrengthTraining
        case .functional, .calisthenics, .fatLoss, .returnToTraining, .olderAdult: .functionalStrengthTraining
        case .hiit: .highIntensityIntervalTraining
        case .aerobicEndurance: .mixedCardio
        case .speedAgility, .plyometrics: .crossTraining
        case .mobility: .flexibility
        case .coreStability: .coreTraining
        case .mindBody: .mindAndBody
        }
    }

    static func distanceType(for activity: HKWorkoutActivityType) -> HKQuantityType? {
        switch activity {
        case .cycling: HKQuantityType(.distanceCycling)
        case .swimming: HKQuantityType(.distanceSwimming)
        case .running, .trackAndField, .soccer, .walking: HKQuantityType(.distanceWalkingRunning)
        default: nil
        }
    }

}
