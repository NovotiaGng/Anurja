import Foundation

struct GlucosePoint: Codable, Identifiable, Hashable, Sendable {
    var time: Date
    var value: Double
    var id: TimeInterval { time.timeIntervalSinceReferenceDate }
}

struct GlucoseSnapshot: Codable, Equatable, Sendable {
    var value: Double
    var trendSymbol: String
    var timeInRange: Int
    var recent: [Double]
    var updatedAt: Date

    /// Preview data only.
    static let demo = GlucoseSnapshot(
        value: 118,
        trendSymbol: "arrow.up.right",
        timeInRange: 86,
        recent: [96, 102, 110, 128, 142, 136, 124, 118, 114, 116, 122, 130, 126, 118],
        updatedAt: Date()
    )
}

enum MealFood: String, Codable, CaseIterable, Identifiable, Sendable {
    case riceDal = "Rice & dal"
    case idliDosa = "Idli / dosa"
    case roti = "Roti & sabzi"
    case biryani = "Biryani"
    case salad = "Salad & curd"
    case somethingElse = "Something else"

    var id: String { rawValue }

    var localizedName: String {
        String(localized: String.LocalizationValue(stringLiteral: rawValue))
    }
}

extension Array where Element == GlucosePoint {
    var currentValue: Double {
        last?.value ?? 0
    }

    var trendSymbol: String {
        guard count >= 2 else { return "arrow.right" }
        let delta = self[count - 1].value - self[count - 2].value
        if delta > 3 { return "arrow.up.right" }
        if delta < -3 { return "arrow.down.right" }
        return "arrow.right"
    }

    var timeInRange: Int {
        guard !isEmpty else { return 0 }
        let inside = filter { $0.value >= 70 && $0.value <= 180 }.count
        return Int((Double(inside) / Double(count) * 100).rounded())
    }

    var averageValue: Int {
        guard !isEmpty else { return 0 }
        let total = reduce(0) { $0 + $1.value }
        return Int((total / Double(count)).rounded())
    }

    var highReadings: Int {
        filter { $0.value > 180 }.count
    }

    var recentRise: Int {
        guard let end = last?.time else { return 0 }
        let window = filter { end.timeIntervalSince($0.time) <= 2 * 60 * 60 }
        guard let high = window.map(\.value).max(), let low = window.map(\.value).min() else { return 0 }
        return Int((high - low).rounded())
    }
}

extension GlucoseSnapshot {
    init(points: [GlucosePoint], updatedAt: Date = Date()) {
        self.value = points.currentValue
        self.trendSymbol = points.trendSymbol
        self.timeInRange = points.timeInRange
        self.recent = Array(points.suffix(24).map(\.value))
        self.updatedAt = updatedAt
    }
}
