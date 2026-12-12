import Foundation

// MARK: - Live session vitals (spec 9.1, 10.3)

public struct HeartRatePoint: Codable, Hashable, Sendable {
    public var date: Date
    public var bpm: Double

    public init(date: Date, bpm: Double) {
        self.date = date
        self.bpm = bpm
    }
}

/// What the watch's live workout session measured, sent to the phone so the
/// phone's workout record carries it.
public struct SessionVitals: Codable, Hashable, Sendable {
    public var start: Date
    public var end: Date
    public var heartRate: [HeartRatePoint]
    public var activeEnergyKilocalories: Double?

    public init(start: Date, end: Date, heartRate: [HeartRatePoint], activeEnergyKilocalories: Double?) {
        self.start = start
        self.end = end
        self.heartRate = heartRate
        self.activeEnergyKilocalories = activeEnergyKilocalories
    }
}

/// Five zones as a share of maximum heart rate: 50-60, 60-70, 70-80, 80-90
/// and 90%+.
public enum HeartRateZones {
    /// Tanaka estimate (208 - 0.7 x age); 190 when age is unknown.
    public static func maxHeartRate(age: Int?) -> Double {
        age.map { 208 - 0.7 * Double($0) } ?? 190
    }

    /// Seconds in each zone. Each reading counts until the next one, at most
    /// 30 seconds, so a gap in the data is not counted as time in a zone.
    public static func seconds(_ points: [HeartRatePoint], maxHeartRate: Double, end: Date) -> [Int] {
        let sorted = points.sorted { $0.date < $1.date }
        var zones = [Double](repeating: 0, count: 5)
        for (index, point) in sorted.enumerated() {
            let next = index + 1 < sorted.count ? sorted[index + 1].date : end
            let share = point.bpm / maxHeartRate
            guard share >= 0.5 else { continue }
            zones[min(4, Int((share - 0.5) * 10))] += min(30, max(0, next.timeIntervalSince(point.date)))
        }
        return zones.map { Int($0.rounded()) }
    }
}

extension Workout {
    /// Adds the watch's heart rate and energy to this workout.
    public mutating func apply(_ vitals: SessionVitals, age: Int?) {
        let inside = vitals.heartRate.filter {
            $0.date >= start.addingTimeInterval(-60) && $0.date <= end.addingTimeInterval(60)
        }
        if !inside.isEmpty {
            averageHeartRate = Int((inside.map(\.bpm).reduce(0, +) / Double(inside.count)).rounded())
            heartRateZoneSeconds = HeartRateZones.seconds(
                inside, maxHeartRate: HeartRateZones.maxHeartRate(age: age), end: min(end, vitals.end))
        }
        if let energy = vitals.activeEnergyKilocalories, energy > 0 { activeEnergyKilocalories = energy }
    }

    /// The watch session and this workout overlap.
    public func overlaps(_ vitals: SessionVitals) -> Bool {
        vitals.start < end.addingTimeInterval(120) && vitals.end > start.addingTimeInterval(-120)
    }
}
