import Foundation

// Readiness and training load engine (spec 9.3, 10.3, 11.5). Pure Foundation:
// no UI, no HealthKit, so every rule here is unit tested.

// MARK: - Training load

/// Acute and chronic load from session load (duration in minutes x RPE).
public struct TrainingLoad: Hashable, Sendable {
    /// Average daily load over the last 7 days, today included.
    public let acute: Double
    /// Average daily load over the last 28 days, today included.
    public let chronic: Double
    /// Days of history the chronic figure covers (1 to 28).
    public let daysOfHistory: Int

    /// Acute:chronic ratio, or nil when there is no chronic load yet.
    public var ratio: Double? { chronic > 0 ? acute / chronic : nil }

    /// Fewer than 21 days of history: the ratio is shown but treated as
    /// low quality, because chronic load is not established yet.
    public var isProvisional: Bool { daysOfHistory < 21 }

    public init(workouts: [Workout], on date: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: date)
        var daily = [Double](repeating: 0, count: 28)
        var earliest: Date?
        for workout in workouts {
            guard let load = workout.sessionLoad else { continue }
            let day = calendar.startOfDay(for: workout.start)
            earliest = min(earliest ?? day, day)
            guard let offset = calendar.dateComponents([.day], from: day, to: today).day, (0..<28).contains(offset)
            else { continue }
            daily[offset] += load
        }
        acute = daily[0..<7].reduce(0, +) / 7
        chronic = daily.reduce(0, +) / 28
        let span = earliest.flatMap { calendar.dateComponents([.day], from: $0, to: today).day } ?? -1
        daysOfHistory = max(0, min(28, span + 1))
    }

    /// Total session load per calendar week, oldest first, for trend charts.
    public static func weeklyTotals(
        _ workouts: [Workout], weeks: Int, endingOn date: Date, calendar: Calendar = .current
    ) -> [Double] {
        guard weeks > 0, let thisWeek = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }
        return (0..<weeks).reversed().map { back in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -back, to: thisWeek.start),
                let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start)
            else { return 0 }
            return workouts.filter { $0.start >= start && $0.start < end }.compactMap(\.sessionLoad).reduce(0, +)
        }
    }
}

// MARK: - Baselines

/// A person's own normal for one signal, built from one device only
/// (spec 9.3: "each athlete's baseline is built from one device at a time").
public struct Baseline: Hashable, Sendable {
    public let mean: Double
    public let standardDeviation: Double
    public let days: Int
    public let sourceID: String

    /// Days of good data needed before a baseline is used.
    public static let minimumDays = 7

    /// Builds the baseline from the 28 days before `date` (today excluded),
    /// using only `sourceID`'s good-quality samples, one value per day
    /// (the daily mean). Returns nil with fewer than `minimumDays` days.
    public init?(samples: [VitalSample], sourceID: String, before date: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: date)
        guard let start = calendar.date(byAdding: .day, value: -28, to: today) else { return nil }
        var byDay: [Date: [Double]] = [:]
        for sample in samples
        where sample.sourceID == sourceID && !sample.isLowQuality && sample.date >= start && sample.date < today {
            byDay[calendar.startOfDay(for: sample.date), default: []].append(sample.value)
        }
        let values = byDay.values.map { $0.reduce(0, +) / Double($0.count) }
        guard values.count >= Self.minimumDays else { return nil }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(values.count - 1)
        // A floor of 5% of the mean stops a very steady week from turning
        // tiny day-to-day changes into large swings.
        self.mean = mean
        self.standardDeviation = max(variance.squareRoot(), abs(mean) * 0.05)
        self.days = values.count
        self.sourceID = sourceID
    }

    public func zScore(_ value: Double) -> Double { (value - mean) / standardDeviation }

    /// The device the baseline should follow: the source of the most recent
    /// good sample. A new watch therefore starts a new baseline instead of
    /// mixing two devices.
    public static func currentSource(in samples: [VitalSample]) -> String? {
        samples.filter { !$0.isLowQuality }.max { $0.date < $1.date }?.sourceID
    }
}

// MARK: - Readiness

/// Everything the score is calculated from. Any input may be missing.
public struct ReadinessInputs: Sendable {
    public var sleep: SleepSummary?
    /// HRV and resting heart rate samples covering at least the last 29 days.
    public var hrvSamples: [VitalSample]
    public var restingHeartRateSamples: [VitalSample]
    public var workouts: [Workout]
    /// Yesterday's water against target (0 to 1+), if a target exists.
    public var waterAdherence: Double?
    /// Yesterday's energy against the target range, if meals were logged.
    public var kcalEaten: Double?
    public var kcalTarget: ClosedRange<Int>?
    /// Bedroom temperature overnight, from Home sensors.
    public var bedroomTemperatureCelsius: Double?
    /// The hottest training room temperature in the last 24 hours.
    public var trainingHeatCelsius: Double?
    public var heatLimits: HeatAlertLimits

    public init(
        sleep: SleepSummary? = nil, hrvSamples: [VitalSample] = [], restingHeartRateSamples: [VitalSample] = [],
        workouts: [Workout] = [],
        waterAdherence: Double? = nil, kcalEaten: Double? = nil, kcalTarget: ClosedRange<Int>? = nil,
        bedroomTemperatureCelsius: Double? = nil, trainingHeatCelsius: Double? = nil,
        heatLimits: HeatAlertLimits = HeatAlertLimits()
    ) {
        self.sleep = sleep
        self.hrvSamples = hrvSamples
        self.restingHeartRateSamples = restingHeartRateSamples
        self.workouts = workouts
        self.waterAdherence = waterAdherence
        self.kcalEaten = kcalEaten
        self.kcalTarget = kcalTarget
        self.bedroomTemperatureCelsius = bedroomTemperatureCelsius
        self.trainingHeatCelsius = trainingHeatCelsius
        self.heatLimits = heatLimits
    }
}

/// The starting model from spec 11.5. Each input becomes a 0 to 100 part
/// score where `neutral` means "a normal day for this person"; the overall
/// score is the weighted mean of the parts that have data, so a missing
/// input never counts as good or bad. Low-quality inputs count half.
public enum ReadinessEngine {
    public static let neutral = 75.0

    /// Needs at least two of sleep, HRV and resting heart rate: training
    /// load and nutrition alone do not say how recovered someone is.
    public static func score(
        _ inputs: ReadinessInputs, on date: Date, calendar: Calendar = .current
    ) -> ReadinessSnapshot? {
        var parts: [ScoredInput] = []

        if let sleep = inputs.sleep, sleep.asleepHours > 0 {
            parts.append(ScoredInput(input: .sleep, score: sleepScore(sleep), value: sleep.asleepHours))
        }
        if let hrv = todayAgainstBaseline(inputs.hrvSamples, on: date, calendar: calendar) {
            parts.append(
                ScoredInput(
                    input: .hrv, score: clamp(neutral + 12 * hrv.baseline.zScore(hrv.value)), value: hrv.value,
                    baseline: hrv.baseline.mean, lowQuality: hrv.lowQuality))
        }
        if let resting = todayAgainstBaseline(inputs.restingHeartRateSamples, on: date, calendar: calendar) {
            parts.append(
                ScoredInput(
                    input: .restingHeartRate, score: clamp(neutral - 12 * resting.baseline.zScore(resting.value)),
                    value: resting.value, baseline: resting.baseline.mean, lowQuality: resting.lowQuality))
        }
        guard parts.count >= 2 else { return nil }

        let load = TrainingLoad(workouts: inputs.workouts, on: date, calendar: calendar)
        if let ratio = load.ratio {
            parts.append(
                ScoredInput(
                    input: .trainingLoad, score: loadScore(ratio: ratio), value: ratio, lowQuality: load.isProvisional))
        }
        if let adherence = nutritionAdherence(inputs) {
            parts.append(ScoredInput(input: .nutrition, score: clamp(30 + 60 * adherence), value: adherence))
        }
        if let environment = environmentScore(inputs) {
            parts.append(ScoredInput(input: .environment, score: environment.score, value: environment.value))
        }

        let weighted = parts.map { (part: $0, weight: $0.input.weight * ($0.lowQuality ? 0.5 : 1)) }
        let total = weighted.map(\.weight).reduce(0, +)
        let score = weighted.map { $0.part.score * $0.weight }.reduce(0, +) / total
        let drivers =
            weighted
            .map {
                ReadinessDriver(
                    input: $0.part.input, impact: ($0.part.score - neutral) * $0.weight / total, value: $0.part.value,
                    baseline: $0.part.baseline)
            }
            .sorted { abs($0.impact) > abs($1.impact) }
        let present = Set(parts.map(\.input))
        return ReadinessSnapshot(
            date: date, score: Int(score.rounded()), drivers: drivers,
            missingInputs: ReadinessInput.allCases.filter { !present.contains($0) },
            lowQualityInputs: parts.filter(\.lowQuality).map(\.input))
    }

    /// 7.5 hours is neutral; each hour more or less moves 15 points.
    /// Deep and REM sleep, when the device reports them, nudge it by up to 5.
    static func sleepScore(_ sleep: SleepSummary) -> Double {
        var score = neutral + (sleep.asleepHours - 7.5) * 15
        if let deep = sleep.deepHours, let rem = sleep.remHours, sleep.asleepHours > 0 {
            // Deep plus REM is typically around 40% of sleep.
            score += max(-5, min(5, ((deep + rem) / sleep.asleepHours - 0.4) * 50))
        }
        return clamp(score)
    }

    /// 0.8 to 1.3 is the usual "sweet spot"; above 1.5 load is rising
    /// faster than the body is used to.
    static func loadScore(ratio: Double) -> Double {
        switch ratio {
        case ..<0.5: 70
        case ..<0.8: 70 + (ratio - 0.5) / 0.3 * 15
        case ...1.3: 85
        case ...1.5: 85 - (ratio - 1.3) / 0.2 * 30
        default: clamp(55 - (ratio - 1.5) * 40)
        }
    }

    static func nutritionAdherence(_ inputs: ReadinessInputs) -> Double? {
        var parts: [Double] = []
        if let water = inputs.waterAdherence { parts.append(min(1, max(0, water))) }
        if let eaten = inputs.kcalEaten, let target = inputs.kcalTarget, eaten > 0 {
            let low = Double(target.lowerBound), high = Double(target.upperBound)
            parts.append(eaten < low ? eaten / low : (eaten > high ? max(0, 1 - (eaten - high) / high) : 1))
        }
        return parts.isEmpty ? nil : parts.reduce(0, +) / Double(parts.count)
    }

    /// A cool bedroom (16 to 20 °C) is neutral-to-good; each degree outside
    /// costs 6 points. Training above the heat limit costs 15.
    static func environmentScore(_ inputs: ReadinessInputs) -> (score: Double, value: Double?)? {
        guard inputs.bedroomTemperatureCelsius != nil || inputs.trainingHeatCelsius != nil else { return nil }
        var score = 85.0
        if let bedroom = inputs.bedroomTemperatureCelsius {
            score -= 6 * max(0, max(16 - bedroom, bedroom - 20))
        }
        if let heat = inputs.trainingHeatCelsius, heat > inputs.heatLimits.maxTemperatureCelsius {
            score -= 15
        }
        return (clamp(score), inputs.bedroomTemperatureCelsius ?? inputs.trainingHeatCelsius)
    }

    /// One input's contribution to the score.
    struct ScoredInput {
        var input: ReadinessInput
        var score: Double
        var value: Double?
        var baseline: Double?
        var lowQuality = false
    }

    /// Today's mean for a signal, and the baseline it is compared with.
    struct Reading {
        var value: Double
        var baseline: Baseline
        /// True when only low-quality samples were available today.
        var lowQuality: Bool
    }

    /// Today's mean for a signal, against a baseline from the same device.
    static func todayAgainstBaseline(
        _ samples: [VitalSample], on date: Date, calendar: Calendar
    ) -> Reading? {
        let todays = samples.filter { calendar.isDate($0.date, inSameDayAs: date) }
        guard let source = Baseline.currentSource(in: todays.isEmpty ? samples : todays) else { return nil }
        let fromSource = todays.filter { $0.sourceID == source }
        let good = fromSource.filter { !$0.isLowQuality }
        let used = good.isEmpty ? fromSource : good
        guard !used.isEmpty,
            let baseline = Baseline(samples: samples, sourceID: source, before: date, calendar: calendar)
        else { return nil }
        let mean = used.map(\.value).reduce(0, +) / Double(used.count)
        return Reading(value: mean, baseline: baseline, lowQuality: good.isEmpty)
    }

    static func clamp(_ value: Double) -> Double { max(0, min(100, value)) }
}

// MARK: - Alerts

/// "Worth a look" flags against the person's own baseline (spec 11.6).
/// They are never diagnoses; the app words them as suggestions.
public enum BaselineAlert: Hashable, Sendable {
    case restingHeartRateHigh(value: Double, baseline: Double)
    case hrvLow(value: Double, baseline: Double)
    case loadSpike(ratio: Double)

    /// Two standard deviations from the person's own normal.
    public static func check(
        _ inputs: ReadinessInputs, on date: Date, calendar: Calendar = .current
    ) -> [BaselineAlert] {
        var alerts: [BaselineAlert] = []
        if let resting = ReadinessEngine.todayAgainstBaseline(
            inputs.restingHeartRateSamples, on: date, calendar: calendar),
            !resting.lowQuality, resting.baseline.zScore(resting.value) >= 2 {
            alerts.append(.restingHeartRateHigh(value: resting.value, baseline: resting.baseline.mean))
        }
        if let hrv = ReadinessEngine.todayAgainstBaseline(inputs.hrvSamples, on: date, calendar: calendar),
            !hrv.lowQuality, hrv.baseline.zScore(hrv.value) <= -2 {
            alerts.append(.hrvLow(value: hrv.value, baseline: hrv.baseline.mean))
        }
        let load = TrainingLoad(workouts: inputs.workouts, on: date, calendar: calendar)
        if !load.isProvisional, let ratio = load.ratio, ratio > 1.5 {
            alerts.append(.loadSpike(ratio: ratio))
        }
        return alerts
    }
}

// MARK: - Provider

/// Gathers the inputs from the other services and scores them. Talks only
/// to protocols, so it runs the same against HealthKit or a test double.
@MainActor
public final class EngineReadinessProvider: ReadinessProvider {
    private let health: any HealthDataProvider
    private let workouts: any WorkoutRepository
    private let nutrition: any NutritionRepository
    private let profiles: any ProfileStore
    private let home: any HomeEnvironmentService
    private let settings: @MainActor () -> (sleepRoomID: String?, heatLimits: HeatAlertLimits)
    private let calendar: Calendar

    public init(
        health: any HealthDataProvider, workouts: any WorkoutRepository, nutrition: any NutritionRepository,
        profiles: any ProfileStore,
        home: any HomeEnvironmentService, calendar: Calendar = .current,
        settings: @escaping @MainActor () -> (sleepRoomID: String?, heatLimits: HeatAlertLimits)
    ) {
        self.health = health
        self.workouts = workouts
        self.nutrition = nutrition
        self.profiles = profiles
        self.home = home
        self.calendar = calendar
        self.settings = settings
    }

    public func inputs(on date: Date) async -> ReadinessInputs {
        let start = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: date)) ?? date
        let yesterday = calendar.date(byAdding: .day, value: -1, to: date) ?? date
        let (sleepRoomID, heatLimits) = settings()
        var inputs = ReadinessInputs(heatLimits: heatLimits)
        if health.isAvailable {
            inputs.sleep = await health.lastNightSleep()
            inputs.hrvSamples = await health.samples(.heartRateVariability, from: start, to: date)
            inputs.restingHeartRateSamples = await health.samples(.restingHeartRate, from: start, to: date)
        }
        let all = workouts.workouts()
        inputs.workouts = all
        inputs.trainingHeatCelsius = all.filter { date.timeIntervalSince($0.end) < 86_400 && $0.end <= date }
            .compactMap(\.roomTemperatureCelsius).max()

        let profile = profiles.load()
        let targets = profile.map(NutritionTargets.init(profile:))
        let water = nutrition.water().filter { calendar.isDate($0.date, inSameDayAs: yesterday) }.reduce(0) {
            $0 + $1.millilitres
        }
        if let targets, water > 0 { inputs.waterAdherence = Double(water) / Double(targets.waterMillilitres) }
        let meals = nutrition.meals().filter { calendar.isDate($0.date, inSameDayAs: yesterday) }
        if !meals.isEmpty {
            inputs.kcalEaten = meals.map(\.kcal).reduce(0, +)
            inputs.kcalTarget = targets?.kcal
        }
        if let sleepRoomID, home.isAvailable {
            inputs.bedroomTemperatureCelsius = await home.places().flatMap(\.rooms).first { $0.id == sleepRoomID }?
                .conditions?.temperatureCelsius
        }
        return inputs
    }

    public func readiness(on date: Date) async -> ReadinessSnapshot? {
        ReadinessEngine.score(await inputs(on: date), on: date, calendar: calendar)
    }

    public func alerts(on date: Date) async -> [BaselineAlert] {
        BaselineAlert.check(await inputs(on: date), on: date, calendar: calendar)
    }
}
