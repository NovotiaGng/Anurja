import Foundation

// Wearable normalisation (spec 9.3): every source arrives as VitalSample or
// Workout values; these rules flag implausible readings, decide which source
// wins when two measure the same thing, and keep the losers as references.

public enum WearableNormalizer {
    // A flat, exhaustive lookup, so the compiler checks every kind is covered.
    // swiftlint:disable cyclomatic_complexity
    /// Readings outside these ranges are kept but flagged low quality.
    public static func plausibleRange(_ kind: VitalKind) -> ClosedRange<Double> {
        switch kind {
        case .heartRate: 25...240
        case .restingHeartRate: 25...120
        case .heartRateVariability: 5...300
        case .bloodPressureSystolic: 60...250
        case .bloodPressureDiastolic: 30...150
        case .bloodGlucose: 20...600
        case .sleep: 0...16
        case .respiratoryRate: 4...40
        case .vo2Max: 10...95
        case .wristTemperature: 30...42
        case .bloodOxygen: 70...100
        case .bodyWeight: 20...300
        case .steps: 0...100_000
        case .activeEnergy: 0...10_000
        }
    }
    // swiftlint:enable cyclomatic_complexity

    public static func flagQuality(_ samples: [VitalSample]) -> [VitalSample] {
        samples.map { sample in
            var sample = sample
            if !plausibleRange(sample.kind).contains(sample.value) { sample.isLowQuality = true }
            return sample
        }
    }

    /// Lower is better. During a session a Bluetooth strap beats a wrist
    /// sensor for heart rate; otherwise the person's primary device wins,
    /// then Apple Health, then the rest.
    public static func rank(sourceID: String, kind: VitalKind, sources: [DataSource], duringSession: Bool) -> Int {
        guard let source = sources.first(where: { $0.id == sourceID }) else { return 50 }
        if source.types[kind]?.isEnabled == false { return 100 }
        if duringSession, kind == .heartRate, source.route == .bluetoothHeartRate { return 0 }
        if source.isPrimary { return 1 }
        return switch source.route {
        case .healthKit: 2
        case .bluetoothHeartRate: 3
        case .vendorCloud: 4
        case .aggregator: 5
        case .fileImport: 6
        }
    }

    /// Samples from different sources that cover the same moment are
    /// duplicates. Heart rate is compared in 5-second buckets, steps and
    /// energy by hour, and daily signals (sleep, HRV, resting heart rate and
    /// the rest) by calendar day.
    static func bucket(_ sample: VitalSample, calendar: Calendar) -> Date {
        switch sample.kind {
        case .heartRate:
            Date(timeIntervalSinceReferenceDate: (sample.date.timeIntervalSinceReferenceDate / 5).rounded(.down) * 5)
        case .steps, .activeEnergy:
            calendar.dateInterval(of: .hour, for: sample.date)?.start ?? sample.date
        default:
            calendar.startOfDay(for: sample.date)
        }
    }

    public struct Merged: Sendable {
        public var kept: [VitalSample]
        /// Duplicates from lower-priority sources, kept for reference only.
        public var references: [VitalSample]
    }

    /// Keeps, for each kind and time bucket, only the best source's samples.
    /// Samples from a source with that data type switched off are dropped
    /// entirely (spec 9.4).
    public static func merge(
        _ samples: [VitalSample], sources: [DataSource], sessions: [DateInterval] = [], calendar: Calendar = .current
    ) -> Merged {
        let flagged = flagQuality(samples).filter { sample in
            sources.first { $0.id == sample.sourceID }?.types[sample.kind]?.isEnabled != false
        }
        struct Key: Hashable { let kind: VitalKind; let bucket: Date }
        let groups = Dictionary(grouping: flagged) { Key(kind: $0.kind, bucket: bucket($0, calendar: calendar)) }
        var merged = Merged(kept: [], references: [])
        for (key, group) in groups {
            let inSession = sessions.contains { $0.contains(key.bucket) }
            let best =
                group.map { rank(sourceID: $0.sourceID, kind: key.kind, sources: sources, duringSession: inSession) }
                .min() ?? 0
            for sample in group {
                if rank(sourceID: sample.sourceID, kind: key.kind, sources: sources, duringSession: inSession) == best {
                    merged.kept.append(sample)
                } else {
                    merged.references.append(sample)
                }
            }
        }
        merged.kept.sort { $0.date < $1.date }
        merged.references.sort { $0.date < $1.date }
        return merged
    }

    /// Two workouts that overlap for more than half of the shorter one are
    /// the same session. The one Anurja recorded wins; between imports, the
    /// higher-priority source wins, then the one with more detail.
    public static func dedupe(
        _ workouts: [Workout], sources: [DataSource]
    ) -> (kept: [Workout], references: [Workout]) {
        func score(_ workout: Workout) -> (Int, Int) {
            let source =
                workout.sourceID.map { rank(sourceID: $0, kind: .heartRate, sources: sources, duringSession: false) }
                ?? -1
            let detail =
                workout.sets.count + workout.splits.count + workout.attempts.count + (workout.rpe == nil ? 0 : 1)
            return (source, -detail)
        }
        var kept: [Workout] = []
        var references: [Workout] = []
        for workout in workouts.sorted(by: { score($0) < score($1) }) {
            if kept.contains(where: { overlapsMostly($0, workout) }) {
                references.append(workout)
            } else {
                kept.append(workout)
            }
        }
        return (kept.sorted { $0.start > $1.start }, references)
    }

    static func overlapsMostly(_ first: Workout, _ second: Workout) -> Bool {
        let overlap = min(first.end, second.end).timeIntervalSince(max(first.start, second.start))
        let shorter = min(first.duration, second.duration)
        return shorter > 0 && overlap > shorter / 2
    }
}
