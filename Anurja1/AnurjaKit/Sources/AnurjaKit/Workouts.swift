import Foundation

/// The logging modes (spec 10.2). Each sport uses one or more.
public enum LoggingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case distancePace, intervals, setsRepsLoad, attempts, poolLaps, match, timed

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .distancePace: "Distance and pace"
        case .intervals: "Intervals and rounds"
        case .setsRepsLoad: "Sets, reps and load"
        case .attempts: "Attempts"
        case .poolLaps: "Pool laps"
        case .match: "Match or game"
        case .timed: "Timed session"
        }
    }

    public var symbol: String {
        switch self {
        case .distancePace: "figure.run"
        case .intervals: "timer"
        case .setsRepsLoad: "dumbbell.fill"
        case .attempts: "list.number"
        case .poolLaps: "figure.pool.swim"
        case .match: "sportscourt.fill"
        case .timed: "clock.fill"
        }
    }
}

/// How a set was recorded (spec 10.3).
public enum RecordingSource: String, Codable, CaseIterable, Sendable {
    case cameraAndWatch, camera, watchOnly, connectedEquipment, manual

    public var name: String {
        switch self {
        case .cameraAndWatch: "Camera and watch"
        case .camera: "Camera"
        case .watchOnly: "Watch"
        case .connectedEquipment: "Connected equipment"
        case .manual: "Logged by hand"
        }
    }

    /// Detected results are estimates and are labelled as such.
    public var isEstimate: Bool { self != .manual && self != .connectedEquipment }
}

public struct LoggedSet: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var exerciseID: String
    public var reps: Int
    public var loadKg: Double?
    public var rpe: Int?
    public var seconds: Int?
    public var source: RecordingSource
    /// 0...1 for detected sets; nil for manual entries.
    public var confidence: Double?

    public init(id: UUID = UUID(), exerciseID: String, reps: Int, loadKg: Double? = nil, rpe: Int? = nil, seconds: Int? = nil, source: RecordingSource = .manual, confidence: Double? = nil) {
        self.id = id
        self.exerciseID = exerciseID
        self.reps = reps
        self.loadKg = loadKg
        self.rpe = rpe
        self.seconds = seconds
        self.source = source
        self.confidence = confidence
    }

    /// Epley estimate, used for strength personal bests. Only meaningful
    /// for loaded sets of 1–10 reps.
    public var estimatedOneRepMax: Double? {
        guard let loadKg, loadKg > 0, (1...10).contains(reps) else { return nil }
        return reps == 1 ? loadKg : loadKg * (1 + Double(reps) / 30)
    }
}

public enum AttemptUnit: String, Codable, CaseIterable, Sendable {
    case metres, points, score

    public var name: String {
        switch self {
        case .metres: "m"
        case .points: "points"
        case .score: "score"
        }
    }
}

public struct Attempt: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var result: Double
    public var unit: AttemptUnit
    public var isFoul: Bool
    public var note: String

    public init(id: UUID = UUID(), result: Double, unit: AttemptUnit, isFoul: Bool = false, note: String = "") {
        self.id = id
        self.result = result
        self.unit = unit
        self.isFoul = isFoul
        self.note = note
    }
}

/// One work interval or round, or one lap (distance and pool modes).
public struct Split: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var seconds: Double
    public var distanceMetres: Double?
    public var restSeconds: Double?

    public init(id: UUID = UUID(), seconds: Double, distanceMetres: Double? = nil, restSeconds: Double? = nil) {
        self.id = id
        self.seconds = seconds
        self.distanceMetres = distanceMetres
        self.restSeconds = restSeconds
    }
}

public enum SwimStroke: String, Codable, CaseIterable, Sendable {
    case freestyle, backstroke, breaststroke, butterfly, mixed

    public var name: String {
        switch self {
        case .freestyle: "Freestyle"
        case .backstroke: "Backstroke"
        case .breaststroke: "Breaststroke"
        case .butterfly: "Butterfly"
        case .mixed: "Mixed"
        }
    }
}

public struct MatchRecord: Codable, Hashable, Sendable {
    public var minutesPlayed: Int
    public var scoreFor: Int
    public var scoreAgainst: Int
    public var stats: String

    public init(minutesPlayed: Int = 0, scoreFor: Int = 0, scoreAgainst: Int = 0, stats: String = "") {
        self.minutesPlayed = minutesPlayed
        self.scoreFor = scoreFor
        self.scoreAgainst = scoreAgainst
        self.stats = stats
    }
}

/// Everything a workout record holds (spec 10.3).
public struct Workout: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var sportID: String?
    public var trainingType: TrainingType?
    public var event: String?
    public var sessionType: SessionType
    public var isPlanned: Bool
    public var mode: LoggingMode
    public var start: Date
    public var end: Date
    public var timeZoneID: String
    public var rpe: Int?
    public var note: String
    public var sets: [LoggedSet]
    public var attempts: [Attempt]
    public var splits: [Split]
    public var poolLengthMetres: Double?
    public var stroke: SwimStroke?
    public var match: MatchRecord?
    public var distanceMetres: Double?
    public var averageHeartRate: Int?
    public var heartRateZoneSeconds: [Int]
    public var activeEnergyKilocalories: Double?
    public var equipmentIDs: [String]
    public var roomTemperatureCelsius: Double?
    public var roomHumidityPercent: Double?
    public var coachComments: [String]
    /// The data source an imported workout came from; nil when Anurja
    /// recorded it (spec 9.3 de-duplication).
    public var sourceID: String? = nil

    public init(id: UUID = UUID(), title: String, sportID: String? = nil, trainingType: TrainingType? = nil, event: String? = nil, sessionType: SessionType, isPlanned: Bool, mode: LoggingMode, start: Date, end: Date, timeZoneID: String = TimeZone.current.identifier, rpe: Int? = nil, note: String = "", sets: [LoggedSet] = [], attempts: [Attempt] = [], splits: [Split] = [], poolLengthMetres: Double? = nil, stroke: SwimStroke? = nil, match: MatchRecord? = nil, distanceMetres: Double? = nil, averageHeartRate: Int? = nil, heartRateZoneSeconds: [Int] = [], activeEnergyKilocalories: Double? = nil, equipmentIDs: [String] = [], roomTemperatureCelsius: Double? = nil, roomHumidityPercent: Double? = nil, coachComments: [String] = []) {
        self.id = id
        self.title = title
        self.sportID = sportID
        self.trainingType = trainingType
        self.event = event
        self.sessionType = sessionType
        self.isPlanned = isPlanned
        self.mode = mode
        self.start = start
        self.end = end
        self.timeZoneID = timeZoneID
        self.rpe = rpe
        self.note = note
        self.sets = sets
        self.attempts = attempts
        self.splits = splits
        self.poolLengthMetres = poolLengthMetres
        self.stroke = stroke
        self.match = match
        self.distanceMetres = distanceMetres
        self.averageHeartRate = averageHeartRate
        self.heartRateZoneSeconds = heartRateZoneSeconds
        self.activeEnergyKilocalories = activeEnergyKilocalories
        self.equipmentIDs = equipmentIDs
        self.roomTemperatureCelsius = roomTemperatureCelsius
        self.roomHumidityPercent = roomHumidityPercent
        self.coachComments = coachComments
    }

    public var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }

    /// Session load: duration in minutes multiplied by session RPE (spec 10.3).
    public var sessionLoad: Double? {
        rpe.map { Double($0) * duration / 60 }
    }

    public var totalReps: Int { sets.reduce(0) { $0 + $1.reps } }

    public var totalDistanceMetres: Double? {
        if let distanceMetres { return distanceMetres }
        let laps = splits.compactMap(\.distanceMetres)
        return laps.isEmpty ? nil : laps.reduce(0, +)
    }

    public var countsAsStrengthDay: Bool {
        mode == .setsRepsLoad || trainingType?.isMuscleStrengthening == true
    }
}

public struct PersonalBest: Hashable, Identifiable, Sendable {
    public enum Kind: Hashable, Sendable {
        case estimatedOneRepMax(exerciseID: String)
        case bestAttempt(event: String)
    }

    public var id: String {
        switch kind {
        case let .estimatedOneRepMax(exerciseID): "e1rm-\(exerciseID)"
        case let .bestAttempt(event): "attempt-\(event)"
        }
    }

    public let kind: Kind
    public let value: Double
    public let date: Date
    public let workoutID: UUID
}

public enum PersonalBests {
    /// Best estimated one-rep max per exercise and best valid attempt per event.
    public static func compute(_ workouts: [Workout]) -> [PersonalBest] {
        var best: [String: PersonalBest] = [:]
        func consider(_ candidate: PersonalBest) {
            if let current = best[candidate.id], current.value >= candidate.value { return }
            best[candidate.id] = candidate
        }
        for workout in workouts {
            for set in workout.sets {
                if let value = set.estimatedOneRepMax {
                    consider(PersonalBest(kind: .estimatedOneRepMax(exerciseID: set.exerciseID), value: value, date: workout.start, workoutID: workout.id))
                }
            }
            if let event = workout.event ?? workout.sportID {
                for attempt in workout.attempts where !attempt.isFoul {
                    consider(PersonalBest(kind: .bestAttempt(event: event), value: attempt.result, date: workout.start, workoutID: workout.id))
                }
            }
        }
        return best.values.sorted { $0.date > $1.date }
    }

    /// Personal bests set in `workout` against everything before it.
    public static func new(in workout: Workout, history: [Workout]) -> [PersonalBest] {
        let before = Dictionary(uniqueKeysWithValues: compute(history.filter { $0.id != workout.id && $0.start < workout.start }).map { ($0.id, $0.value) })
        return compute([workout]).filter { pb in before[pb.id].map { pb.value > $0 } ?? true }
    }
}

/// Weekly activity against the commonly recommended adult targets
/// (spec 7.2): 150–300 active minutes and two muscle-strengthening days.
public struct WeeklyGoals: Hashable, Sendable {
    public static let activeMinutesTarget = 150...300
    public static let strengthDaysTarget = 2

    public let activeMinutes: Int
    public let strengthDays: Int

    public init(workouts: [Workout], extraActiveMinutes: Int = 0, weekContaining date: Date, calendar: Calendar = .current) {
        let week = calendar.dateInterval(of: .weekOfYear, for: date)
        let inWeek = workouts.filter { week?.contains($0.start) ?? false }
        activeMinutes = Int(inWeek.reduce(0) { $0 + $1.duration } / 60) + extraActiveMinutes
        strengthDays = Set(inWeek.filter(\.countsAsStrengthDay).map { calendar.startOfDay(for: $0.start) }).count
    }
}

public enum WorkoutExport {
    /// One row per workout, for "export history as CSV" (spec 10.4).
    public static func csv(_ workouts: [Workout]) -> String {
        let header = "id,title,sport,training_type,session_type,planned,mode,start,end,time_zone,duration_min,rpe,session_load,total_reps,distance_m,avg_heart_rate,note"
        let formatter = ISO8601DateFormatter()
        func field(_ text: String) -> String {
            text.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) ? "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : text
        }
        let rows = workouts.sorted { $0.start < $1.start }.map { w in
            [
                w.id.uuidString, field(w.title), w.sportID ?? "", w.trainingType?.rawValue ?? "", w.sessionType.rawValue, w.isPlanned ? "yes" : "no", w.mode.rawValue,
                formatter.string(from: w.start), formatter.string(from: w.end), w.timeZoneID, String(format: "%.1f", w.duration / 60),
                w.rpe.map(String.init) ?? "", w.sessionLoad.map { String(format: "%.0f", $0) } ?? "", String(w.totalReps),
                w.totalDistanceMetres.map { String(format: "%.0f", $0) } ?? "", w.averageHeartRate.map(String.init) ?? "", field(w.note)
            ].joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\n") + "\n"
    }
}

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
        let inside = vitals.heartRate.filter { $0.date >= start.addingTimeInterval(-60) && $0.date <= end.addingTimeInterval(60) }
        if !inside.isEmpty {
            averageHeartRate = Int((inside.map(\.bpm).reduce(0, +) / Double(inside.count)).rounded())
            heartRateZoneSeconds = HeartRateZones.seconds(inside, maxHeartRate: HeartRateZones.maxHeartRate(age: age), end: min(end, vitals.end))
        }
        if let energy = vitals.activeEnergyKilocalories, energy > 0 { activeEnergyKilocalories = energy }
    }

    /// The watch session and this workout overlap.
    public func overlaps(_ vitals: SessionVitals) -> Bool {
        vitals.start < end.addingTimeInterval(120) && vitals.end > start.addingTimeInterval(-120)
    }
}
