import AnurjaKit
import Foundation
import HealthKit

extension HealthKitProvider {
    // MARK: Helpers

    func exists(externalID: String, type: HKSampleType) async -> Bool {
        let predicate = HKQuery.predicateForObjects(
            withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: [externalID])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.sample(type: type, predicate: predicate)], sortDescriptors: [], limit: 1)
        return ((try? await descriptor.result(for: store)) ?? []).isEmpty == false
    }

    func saveOnce(_ samples: [HKSample], externalID: String, type: HKSampleType) async -> Bool {
        guard isAvailable, !samples.isEmpty else { return false }
        if await exists(externalID: externalID, type: type) { return true }
        do {
            try await store.save(samples)
            return true
        } catch {
            return false
        }
    }

    func sum(_ type: HKQuantityType, unit: HKUnit, in interval: DateInterval) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: predicate), options: .cumulativeSum)
        return try? await descriptor.result(for: store)?.sumQuantity()?.doubleValue(for: unit)
    }

    /// Health merges overlapping step and energy samples from several
    /// devices in its statistics, so the sums are not double counted.
    func dailySums(
        _ type: HKQuantityType, kind: VitalKind, from start: Date, to end: Date
    ) async -> [VitalSample] {
        let calendar = Calendar.current
        let anchor = calendar.startOfDay(for: start)
        let predicate = HKQuery.predicateForSamples(withStart: anchor, end: end)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: predicate), options: .cumulativeSum,
            anchorDate: anchor, intervalComponents: DateComponents(day: 1))
        guard let collection = try? await descriptor.result(for: store) else { return [] }
        let unit = Self.unit(kind)
        return collection.statistics().compactMap { statistics in
            statistics.sumQuantity().map {
                VitalSample(
                    kind: kind, value: $0.doubleValue(for: unit), date: statistics.startDate, sourceID: "health")
            }
        }
    }

    struct SleepNight {
        var asleep: TimeInterval = 0
        var deep: TimeInterval = 0
        var rem: TimeInterval = 0
        var awakenings = 0
        var sawStages = false

        var summary: SleepSummary? {
            guard asleep > 0 else { return nil }
            return SleepSummary(
                asleepHours: asleep / 3600, deepHours: sawStages ? deep / 3600 : nil,
                remHours: sawStages ? rem / 3600 : nil, awakenings: awakenings)
        }
    }

    /// Sleep from the source with the most asleep time, so a watch and a ring
    /// recording the same night are not added together (spec 9.3).
    func sleepSegments(from start: Date, to end: Date) async -> SleepNight {
        guard isAvailable else { return SleepNight() }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: Self.sleepType, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)])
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
    func nightlySleep(from start: Date, to end: Date) async -> [VitalSample] {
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
