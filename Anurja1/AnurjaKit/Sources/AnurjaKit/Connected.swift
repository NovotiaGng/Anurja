import Foundation

// MARK: - Home view (spec 4.3)

public enum HomePlaceKind: String, Codable, Sendable {
    case home, gym
}

public struct RoomConditions: Codable, Hashable, Sendable {
    public var temperatureCelsius: Double?
    public var humidityPercent: Double?
    public var carbonDioxidePPM: Double?
    public var airQualityIndex: Int?
    public var lightLux: Double?
    public var updated: Date

    public init(
        temperatureCelsius: Double? = nil, humidityPercent: Double? = nil, carbonDioxidePPM: Double? = nil,
        airQualityIndex: Int? = nil, lightLux: Double? = nil, updated: Date
    ) {
        self.temperatureCelsius = temperatureCelsius
        self.humidityPercent = humidityPercent
        self.carbonDioxidePPM = carbonDioxidePPM
        self.airQualityIndex = airQualityIndex
        self.lightLux = lightLux
        self.updated = updated
    }
}

public struct HomeRoom: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public var conditions: RoomConditions?

    public init(id: String, name: String, conditions: RoomConditions?) {
        self.id = id
        self.name = name
        self.conditions = conditions
    }
}

public struct HomeScene: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct HomePlace: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let kind: HomePlaceKind
    public var rooms: [HomeRoom]
    public var scenes: [HomeScene]

    public init(id: String, name: String, kind: HomePlaceKind, rooms: [HomeRoom], scenes: [HomeScene]) {
        self.id = id
        self.name = name
        self.kind = kind
        self.rooms = rooms
        self.scenes = scenes
    }
}

/// The scenes Anurja suggests creating (spec 4.3). They run only once the
/// person has made a matching scene in the Home app.
public enum SuggestedScene: String, CaseIterable, Sendable {
    case recoveryNight, wakeUp, postSession, strengthSession, conditioning, mobilityCooldown

    public var kind: HomePlaceKind {
        switch self {
        case .recoveryNight, .wakeUp, .postSession: .home
        case .strengthSession, .conditioning, .mobilityCooldown: .gym
        }
    }

    public var name: String {
        switch self {
        case .recoveryNight: "Recovery Night"
        case .wakeUp: "Wake-up"
        case .postSession: "Post-session recovery"
        case .strengthSession: "Strength Session"
        case .conditioning: "Conditioning"
        case .mobilityCooldown: "Mobility and Cooldown"
        }
    }

    public var summary: String {
        switch self {
        case .recoveryNight:
            "Dims lights, sets the AC or fan to your sleep temperature and silences non-essential devices."
        case .wakeUp: "Gradual light-up with a morning readiness summary, scaled to today's session."
        case .postSession: "Shifts lights and climate to a recovery setting after a hard session."
        case .strengthSession: "Bright lighting, fan or AC up, optional music."
        case .conditioning: "Maximum ventilation and energetic lighting."
        case .mobilityCooldown: "Softer lighting and calmer music for the end of the session."
        }
    }
}

/// Heat-stress limits for the gym (spec 4.3). Defaults are general guidance
/// that the coach can change.
public struct HeatAlertLimits: Codable, Hashable, Sendable {
    public var maxTemperatureCelsius: Double
    public var maxHumidityPercent: Double

    public init(maxTemperatureCelsius: Double = 32, maxHumidityPercent: Double = 70) {
        self.maxTemperatureCelsius = maxTemperatureCelsius
        self.maxHumidityPercent = maxHumidityPercent
    }

    public func isExceeded(by conditions: RoomConditions) -> Bool {
        (conditions.temperatureCelsius ?? 0) > maxTemperatureCelsius
            || (conditions.humidityPercent ?? 0) > maxHumidityPercent
    }
}

// MARK: - Connected devices (spec 9.2, 9.4)

public enum DataRoute: String, Codable, CaseIterable, Identifiable, Sendable {
    case healthKit, vendorCloud, aggregator, bluetoothHeartRate, fileImport

    public var id: String { rawValue }

    /// Routes that bring in a separate copy of the data, which can be
    /// deleted on disconnect. Apple Health is read in place, and a live
    /// sensor's readings only become part of workouts.
    public var keepsCopies: Bool {
        switch self {
        case .vendorCloud, .aggregator, .fileImport: true
        case .healthKit, .bluetoothHeartRate: false
        }
    }

    public var name: String {
        switch self {
        case .healthKit: "Apple Health"
        case .vendorCloud: "Watch brand account"
        case .aggregator: "Aggregator service"
        case .bluetoothHeartRate: "Bluetooth heart rate"
        case .fileImport: "File import (FIT, GPX, TCX)"
        }
    }

    public var summary: String {
        switch self {
        case .healthKit:
            "Reads what your watch or app writes to Apple Health. Covers many brands, though the data types vary."
        case .vendorCloud:
            "Sign in to your watch brand's account and approve access. Needs a server, so it is not available yet."
        case .aggregator: "One connection that covers many brands, through a third party. Not available yet."
        case .bluetoothHeartRate: "Live heart rate from chest straps and watches that broadcast it, with no cloud."
        case .fileImport: "Import workout files exported from any device."
        }
    }

    public var symbol: String {
        switch self {
        case .healthKit: "heart.text.square"
        case .vendorCloud: "icloud"
        case .aggregator: "square.stack.3d.down.right"
        case .bluetoothHeartRate: "dot.radiowaves.left.and.right"
        case .fileImport: "doc.badge.plus"
        }
    }
}

public struct DataTypeSetting: Codable, Hashable, Sendable {
    public var isEnabled: Bool
    public var isSharedWithCoach: Bool

    public init(isEnabled: Bool = true, isSharedWithCoach: Bool = false) {
        self.isEnabled = isEnabled
        self.isSharedWithCoach = isSharedWithCoach
    }
}

public struct DataSource: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var route: DataRoute
    public var isPrimary: Bool
    public var lastSync: Date?
    public var types: [VitalKind: DataTypeSetting]

    public init(
        id: String, name: String, route: DataRoute, isPrimary: Bool, lastSync: Date?,
        types: [VitalKind: DataTypeSetting]
    ) {
        self.id = id
        self.name = name
        self.route = route
        self.isPrimary = isPrimary
        self.lastSync = lastSync
        self.types = types
    }
}

// MARK: - Sharing (spec 10.4, 11.7, 13)

public enum CoachRole: String, Codable, CaseIterable, Sendable {
    case coach, personalTrainer, physio, nutritionist
}

public struct CoachShare: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var role: CoachRole
    public var sharedTypes: Set<VitalKind>
    public var sharesWorkouts: Bool
    public var sharesNutrition: Bool
    public var since: Date

    public init(
        id: String, name: String, role: CoachRole, sharedTypes: Set<VitalKind>, sharesWorkouts: Bool,
        sharesNutrition: Bool, since: Date
    ) {
        self.id = id
        self.name = name
        self.role = role
        self.sharedTypes = sharedTypes
        self.sharesWorkouts = sharesWorkouts
        self.sharesNutrition = sharesNutrition
        self.since = since
    }
}

public enum SyncState: Hashable, Sendable {
    case notSignedIn
    case idle(lastSync: Date?)
    case syncing
    case pending(count: Int)
}

/// What a coach sees for one athlete who shared data (spec 4.2).
public struct AthleteSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var sportID: String?
    public var readiness: ReadinessSnapshot?
    public var weeklyLoad: [Double]
    public var sleepHours: [Double]
    public var hrv: [Double]
    public var nutritionAdherence: Double?
    public var recentWorkouts: [Workout]

    public init(
        id: String, name: String, sportID: String?, readiness: ReadinessSnapshot?, weeklyLoad: [Double],
        sleepHours: [Double], hrv: [Double], nutritionAdherence: Double?, recentWorkouts: [Workout]
    ) {
        self.id = id
        self.name = name
        self.sportID = sportID
        self.readiness = readiness
        self.weeklyLoad = weeklyLoad
        self.sleepHours = sleepHours
        self.hrv = hrv
        self.nutritionAdherence = nutritionAdherence
        self.recentWorkouts = recentWorkouts
    }

    /// Only what the athlete chose to share with this coach (spec 9.4, 13):
    /// readiness when any vital is shared, sleep and HRV per type, load and
    /// workouts with workouts, adherence with nutrition. Notes stay private.
    public func filtered(for share: CoachShare) -> AthleteSummary {
        AthleteSummary(
            id: id, name: name, sportID: sportID,
            readiness: share.sharedTypes.isEmpty ? nil : readiness,
            weeklyLoad: share.sharesWorkouts ? weeklyLoad : [],
            sleepHours: share.sharedTypes.contains(.sleep) ? sleepHours : [],
            hrv: share.sharedTypes.contains(.heartRateVariability) ? hrv : [],
            nutritionAdherence: share.sharesNutrition ? nutritionAdherence : nil,
            recentWorkouts: share.sharesWorkouts
                ? recentWorkouts.map { workout in
                    var shared = workout
                    shared.note = ""
                    return shared
                } : [])
    }
}

// MARK: - Exercise detection (spec 8.6)

public enum DetectionMode: String, Codable, CaseIterable, Sendable {
    case auto, assisted, watchOnly, manual
}

public enum DetectionAvailability: Hashable, Sendable {
    case unavailable
    case permissionDenied
    case ready
}

public enum DetectionState: Hashable, Sendable {
    case idle
    /// Waiting until the whole body is in view (the pre-set check).
    case lookingForBody
    case bodyDetected
    case counting
    case paused
}

/// One of the 33 MediaPipe pose landmarks, in normalised image coordinates.
public struct PoseLandmark: Codable, Hashable, Sendable {
    // Standard coordinate names, as in MediaPipe's output.
    // swiftlint:disable:next identifier_name
    public var x: Double
    // swiftlint:disable:next identifier_name
    public var y: Double
    public var visibility: Double

    // swiftlint:disable:next identifier_name
    public init(x: Double, y: Double, visibility: Double) {
        self.x = x
        self.y = y
        self.visibility = visibility
    }

    /// Landmark index pairs that draw the skeleton (MediaPipe pose topology).
    public static let connections: [(Int, Int)] = [
        (11, 12), (11, 13), (13, 15), (12, 14), (14, 16), (11, 23), (12, 24), (23, 24),
        (23, 25), (25, 27), (27, 29), (29, 31), (27, 31), (24, 26), (26, 28), (28, 30), (30, 32), (28, 32),
        (0, 11), (0, 12)
    ]
}

/// A detected set, waiting for the athlete to confirm or correct it.
public struct DetectedSet: Codable, Hashable, Sendable {
    public var exerciseID: String
    public var reps: Int
    public var confidence: Double
    public var source: RecordingSource
    public var tempoDownSeconds: Double?
    public var tempoUpSeconds: Double?
    /// Average change in the counted joint's angle per rep.
    public var rangeOfMotionDegrees: Double?
    public var cues: [FormCue]

    public init(
        exerciseID: String, reps: Int, confidence: Double, source: RecordingSource, rangeOfMotionDegrees: Double? = nil,
        cues: [FormCue] = []
    ) {
        self.exerciseID = exerciseID
        self.reps = reps
        self.confidence = confidence
        self.source = source
        self.rangeOfMotionDegrees = rangeOfMotionDegrees
        self.cues = cues
    }
}

/// Glanceable data for widgets, complications and the watch.
public struct GlanceSnapshot: Codable, Hashable, Sendable {
    public var readinessScore: Int?
    public var readinessBand: ReadinessBand?
    public var nextSessionName: String?
    public var nextSessionDate: Date?
    public var waterMillilitres: Int
    public var waterTarget: Int

    public init(
        readinessScore: Int?, readinessBand: ReadinessBand?, nextSessionName: String?, nextSessionDate: Date?,
        waterMillilitres: Int, waterTarget: Int
    ) {
        self.readinessScore = readinessScore
        self.readinessBand = readinessBand
        self.nextSessionName = nextSessionName
        self.nextSessionDate = nextSessionDate
        self.waterMillilitres = waterMillilitres
        self.waterTarget = waterTarget
    }
}
