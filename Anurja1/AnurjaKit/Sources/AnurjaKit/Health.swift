import Foundation

/// The data types Anurja reads (spec 9.1, 11.3, 11.4).
public enum VitalKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case heartRate, restingHeartRate, heartRateVariability, bloodPressureSystolic, bloodPressureDiastolic
    case bloodGlucose, sleep, respiratoryRate, vo2Max, wristTemperature, bloodOxygen, bodyWeight, steps, activeEnergy

    public var id: String { rawValue }

    public var unit: String {
        switch self {
        case .heartRate, .restingHeartRate: "bpm"
        case .heartRateVariability: "ms"
        case .bloodPressureSystolic, .bloodPressureDiastolic: "mmHg"
        case .bloodGlucose: "mg/dL"
        case .sleep: "h"
        case .respiratoryRate: "breaths/min"
        case .vo2Max: "mL/kg/min"
        case .wristTemperature: "°C"
        case .bloodOxygen: "%"
        case .bodyWeight: "kg"
        case .steps: "steps"
        case .activeEnergy: "kcal"
        }
    }

    /// Shown as trends against the person's own baseline (spec 4.1, 7.2).
    public static let trendKinds: [VitalKind] = [
        .restingHeartRate, .heartRateVariability, .sleep, .bloodPressureSystolic, .bloodGlucose, .bodyWeight
    ]
}

public struct VitalSample: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var kind: VitalKind
    public var value: Double
    public var date: Date
    public var sourceID: String
    /// Gaps, poor wear time or motion artefacts (spec 9.3).
    public var isLowQuality: Bool

    public init(
        id: UUID = UUID(), kind: VitalKind, value: Double, date: Date, sourceID: String, isLowQuality: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.value = value
        self.date = date
        self.sourceID = sourceID
        self.isLowQuality = isLowQuality
    }
}

public struct SleepSummary: Codable, Hashable, Sendable {
    public var asleepHours: Double
    public var deepHours: Double?
    public var remHours: Double?
    public var awakenings: Int?

    public init(asleepHours: Double, deepHours: Double? = nil, remHours: Double? = nil, awakenings: Int? = nil) {
        self.asleepHours = asleepHours
        self.deepHours = deepHours
        self.remHours = remHours
        self.awakenings = awakenings
    }
}

public struct ActivitySummary: Codable, Hashable, Sendable {
    public var steps: Int
    public var activeEnergyKilocalories: Double
    public var activeMinutes: Int

    public init(steps: Int, activeEnergyKilocalories: Double, activeMinutes: Int) {
        self.steps = steps
        self.activeEnergyKilocalories = activeEnergyKilocalories
        self.activeMinutes = activeMinutes
    }
}

/// Green, amber and red status flags (spec 4.2).
public enum ReadinessBand: String, Codable, CaseIterable, Sendable {
    case green, amber, red

    public init(score: Int) {
        self = score >= 70 ? .green : (score >= 45 ? .amber : .red)
    }
}

/// One reason the score moved (spec 11.5: "always shows why it moved").
public struct ReadinessDriver: Codable, Hashable, Identifiable, Sendable {
    public var id: String { input.rawValue }
    public let input: ReadinessInput
    /// Points this input added or removed against a neutral day.
    public let impact: Double
    /// Today's value in the input's own unit (hours of sleep, ms of HRV,
    /// bpm, acute:chronic ratio, adherence 0 to 1, °C).
    public let value: Double?
    /// The person's own baseline for HRV and resting heart rate.
    public let baseline: Double?

    public init(input: ReadinessInput, impact: Double, value: Double? = nil, baseline: Double? = nil) {
        self.input = input
        self.impact = impact
        self.value = value
        self.baseline = baseline
    }
}

/// The readiness inputs and their illustrative weights (spec 11.5).
public enum ReadinessInput: String, Codable, CaseIterable, Sendable {
    case sleep, hrv, restingHeartRate, trainingLoad, nutrition, environment

    public var weight: Double {
        switch self {
        case .sleep: 0.25
        case .hrv: 0.25
        case .restingHeartRate: 0.15
        case .trainingLoad: 0.20
        case .nutrition: 0.10
        case .environment: 0.05
        }
    }
}

public struct ReadinessSnapshot: Codable, Hashable, Sendable {
    public let date: Date
    public let score: Int
    public let drivers: [ReadinessDriver]
    /// Inputs that had no data or only low-quality data.
    public let missingInputs: [ReadinessInput]
    /// Inputs counted at half weight: gaps, poor wear time, or a baseline
    /// that is still being built (spec 9.3).
    public let lowQualityInputs: [ReadinessInput]
    public var coachOverride: ReadinessBand?

    public init(
        date: Date, score: Int, drivers: [ReadinessDriver], missingInputs: [ReadinessInput] = [],
        lowQualityInputs: [ReadinessInput] = [], coachOverride: ReadinessBand? = nil
    ) {
        self.date = date
        self.score = max(0, min(100, score))
        self.drivers = drivers
        self.missingInputs = missingInputs
        self.lowQualityInputs = lowQualityInputs
        self.coachOverride = coachOverride
    }

    public var band: ReadinessBand { coachOverride ?? ReadinessBand(score: score) }
}

// MARK: - Nutrition

public struct FoodItem: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let category: String
    public let serving: String
    public let carbs: Double
    public let fiber: Double
    public let protein: Double
    public let fat: Double
    public let kcal: Double
    public let allergens: [String]
    public let keywords: [String]

    public init(
        id: String, name: String, category: String, serving: String, carbs: Double, fiber: Double, protein: Double,
        fat: Double, kcal: Double, allergens: [String], keywords: [String]
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.serving = serving
        self.carbs = carbs
        self.fiber = fiber
        self.protein = protein
        self.fat = fat
        self.kcal = kcal
        self.allergens = allergens
        self.keywords = keywords
    }
}

public enum MealSlot: String, Codable, CaseIterable, Identifiable, Sendable {
    case breakfast, lunch, snack, dinner, preWorkout, postWorkout

    public var id: String { rawValue }
}

public struct MealEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var slot: MealSlot
    public var foodID: String?
    public var name: String
    public var servings: Double
    public var kcal: Double
    public var protein: Double
    public var carbs: Double
    public var fat: Double

    public init(
        id: UUID = UUID(), date: Date, slot: MealSlot, foodID: String? = nil, name: String, servings: Double = 1,
        kcal: Double, protein: Double, carbs: Double, fat: Double
    ) {
        self.id = id
        self.date = date
        self.slot = slot
        self.foodID = foodID
        self.name = name
        self.servings = servings
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }

    public init(food: FoodItem, servings: Double, slot: MealSlot, date: Date) {
        self.init(
            date: date, slot: slot, foodID: food.id, name: food.name, servings: servings, kcal: food.kcal * servings,
            protein: food.protein * servings, carbs: food.carbs * servings, fat: food.fat * servings)
    }
}

public struct WaterEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var millilitres: Int

    public init(id: UUID = UUID(), date: Date, millilitres: Int) {
        self.id = id
        self.date = date
        self.millilitres = millilitres
    }
}

/// General guidance ranges, labelled as such in the app. A coach or
/// nutritionist can set training-day targets instead (spec 11.2).
public struct NutritionTargets: Hashable, Sendable {
    public let kcal: ClosedRange<Int>?
    public let proteinGrams: ClosedRange<Int>?
    public let waterMillilitres: Int

    /// No extreme targets: the lower bound never goes below a general floor
    /// (spec 7.4, "Healthy nutrition guardrails").
    public static let minimumKcal = 1500

    static func proteinPerKg(_ profile: UserProfile) -> ClosedRange<Double> {
        switch profile.goal {
        case .buildMuscle, .getStronger, .loseFat: 1.6...2.2
        case .improveStamina: 1.2...1.6
        default: profile.mode == .athlete ? 1.4...2.0 : 1.0...1.2
        }
    }

    public init(profile: UserProfile) {
        let weight = profile.weightKg
        waterMillilitres = weight.map { max(2000, Int(($0 * 35 / 250).rounded()) * 250) } ?? 2000
        guard let weight, weight > 0 else {
            kcal = nil
            proteinGrams = nil
            return
        }
        let gramsPerKg = Self.proteinPerKg(profile)
        proteinGrams = Int((weight * gramsPerKg.lowerBound).rounded())...Int((weight * gramsPerKg.upperBound).rounded())
        guard let height = profile.heightCm, let age = profile.age() else {
            kcal = nil
            return
        }
        // Mifflin-St Jeor resting energy; "not said" uses the midpoint.
        let base = 10 * weight + 6.25 * height - 5 * Double(age)
        let resting: Double =
            switch profile.sex {
            case .male: base + 5
            case .female: base - 161
            case .notSaid: base - 78
            }
        let activity = 1.2 + 0.075 * Double(min(7, max(0, profile.daysPerWeek)))
        let maintenance = resting * activity
        let (low, high): (Double, Double) =
            switch profile.goal {
            case .loseFat: (maintenance * 0.80, maintenance * 0.90)
            case .buildMuscle: (maintenance * 1.05, maintenance * 1.10)
            default: (maintenance * 0.95, maintenance * 1.05)
            }
        let lower = max(Self.minimumKcal, Int((low / 50).rounded()) * 50)
        kcal = lower...max(lower, Int((high / 50).rounded()) * 50)
    }
}

public enum FoodDatabase {
    public static var categories: [String] {
        var seen: [String] = []
        for item in all where !seen.contains(item.category) {
            seen.append(item.category)
        }
        return seen
    }

    public static func search(_ text: String, category: String? = nil) -> [FoodItem] {
        let query = text.lowercased().trimmingCharacters(in: .whitespaces)
        return all.filter { item in
            guard category == nil || item.category == category else { return false }
            guard !query.isEmpty else { return true }
            return item.name.lowercased().contains(query) || item.keywords.contains { $0.contains(query) }
        }
    }

    public static func food(id: String) -> FoodItem? {
        all.first { $0.id == id }
    }
}
