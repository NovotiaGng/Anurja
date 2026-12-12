import Foundation

/// The training type library (spec 6.1).
public enum TrainingType: String, Codable, CaseIterable, Identifiable, Sendable {
    case power, strength, hypertrophy, muscularEndurance, aerobicEndurance, hiit, speedAgility, plyometrics
    case functional, calisthenics, mobility, coreStability, mindBody, fatLoss, returnToTraining, olderAdult

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .power: "Power training"
        case .strength: "Strength training"
        case .hypertrophy: "Hypertrophy (muscle building)"
        case .muscularEndurance: "Muscular endurance"
        case .aerobicEndurance: "Aerobic endurance"
        case .hiit: "High-intensity interval training (HIIT)"
        case .speedAgility: "Speed and agility"
        case .plyometrics: "Plyometrics"
        case .functional: "Functional and circuit training"
        case .calisthenics: "Calisthenics and bodyweight"
        case .mobility: "Mobility and flexibility"
        case .coreStability: "Core and stability"
        case .mindBody: "Mind-body (yoga, breathing)"
        case .fatLoss: "Fat-loss programs"
        case .returnToTraining: "Return to training"
        case .olderAdult: "Older adult fitness"
        }
    }

    public var symbol: String {
        switch self {
        case .power: "bolt.fill"
        case .strength: "figure.strengthtraining.traditional"
        case .hypertrophy: "figure.strengthtraining.functional"
        case .muscularEndurance: "repeat"
        case .aerobicEndurance: "heart.fill"
        case .hiit: "timer"
        case .speedAgility: "hare.fill"
        case .plyometrics: "arrow.up.circle.fill"
        case .functional: "figure.cross.training"
        case .calisthenics: "figure.core.training"
        case .mobility: "figure.flexibility"
        case .coreStability: "figure.core.training"
        case .mindBody: "figure.mind.and.body"
        case .fatLoss: "flame.fill"
        case .returnToTraining: "arrow.uturn.backward.circle.fill"
        case .olderAdult: "figure.walk"
        }
    }

    public var purpose: String {
        switch self {
        case .power: "Move force quickly: jumping, throwing, sprinting and explosive lifting"
        case .strength: "Lift heavier loads and get stronger"
        case .hypertrophy: "Increase muscle size"
        case .muscularEndurance: "Sustain effort over many repetitions"
        case .aerobicEndurance: "Build stamina and heart health"
        case .hiit: "Improve fitness in short, hard efforts"
        case .speedAgility: "Faster acceleration and change of direction"
        case .plyometrics: "Jumping and bounding for elastic power"
        case .functional: "Whole-body fitness with varied movements"
        case .calisthenics: "Strength using bodyweight"
        case .mobility: "Range of motion and joint health"
        case .coreStability: "Trunk strength and balance"
        case .mindBody: "Recovery, balance and stress control"
        case .fatLoss: "Reduce body fat in a sustainable way"
        case .returnToTraining: "Rebuild gradually after a break or injury, ideally with a physiotherapist"
        case .olderAdult: "Strength, balance and everyday function"
        }
    }

    public var loggingMode: LoggingMode {
        switch self {
        case .power, .strength, .hypertrophy, .muscularEndurance, .plyometrics, .calisthenics, .coreStability,
            .returnToTraining, .olderAdult:
            .setsRepsLoad
        case .aerobicEndurance, .speedAgility: .distancePace
        case .hiit, .functional: .intervals
        case .mobility, .mindBody: .timed
        case .fatLoss: .setsRepsLoad
        }
    }

    public var keyMetrics: [String] {
        switch self {
        case .power: ["Load", "Reps", "Bar speed or jump height and power where sensors exist", "Rest time"]
        case .strength: ["Volume", "Estimated one-rep max", "Personal bests"]
        case .hypertrophy: ["Weekly sets per muscle group", "Volume", "Progression"]
        case .muscularEndurance: ["Reps to fatigue", "Time", "Load"]
        case .aerobicEndurance: ["Duration", "Distance", "Heart rate zones", "Pace"]
        case .hiit: ["Work and rest times", "Rounds", "Heart rate peaks and recovery"]
        case .speedAgility: ["Times", "Splits", "Repetitions"]
        case .plyometrics: ["Jump count", "Jump height", "Contacts per session"]
        case .functional: ["Rounds", "Time", "Reps", "Heart rate"]
        case .calisthenics: ["Reps", "Hold times", "Progression level"]
        case .mobility: ["Duration", "Routine", "Range of motion notes"]
        case .coreStability: ["Hold times", "Reps", "Progression"]
        case .mindBody: ["Duration", "Breathing rate", "Heart rate variability"]
        case .fatLoss: ["Weekly activity minutes", "Steps", "Body measurements", "Trends"]
        case .returnToTraining: ["Pain and comfort ratings", "Load progression"]
        case .olderAdult: ["Reps", "Balance holds", "Walking tests", "Steps"]
        }
    }

    /// Strength-type sessions count towards the weekly muscle-strengthening
    /// days goal (spec 7.2).
    public var isMuscleStrengthening: Bool {
        switch self {
        case .power, .strength, .hypertrophy, .muscularEndurance, .calisthenics, .coreStability, .functional,
            .olderAdult, .returnToTraining, .fatLoss:
            true
        default: false
        }
    }
}

public enum ProgramLevel: String, Codable, CaseIterable, Sendable {
    case beginner, intermediate, advanced

    public var name: String {
        switch self {
        case .beginner: "Beginner"
        case .intermediate: "Intermediate"
        case .advanced: "Advanced"
        }
    }
}

/// One exercise in a plan, with its targets (spec 8.1, "Prescriptions").
public struct Prescription: Codable, Hashable, Identifiable, Sendable {
    public var id: String { exerciseID }
    public let exerciseID: String
    public var sets: Int
    public var reps: String
    public var target: String?
    public var restSeconds: Int
    public var tempo: String?

    public init(
        _ exerciseID: String, sets: Int, reps: String, target: String? = nil, rest: Int = 90, tempo: String? = nil
    ) {
        self.exerciseID = exerciseID
        self.sets = sets
        self.reps = reps
        self.target = target
        self.restSeconds = rest
        self.tempo = tempo
    }

    public var exercise: Exercise? { ExerciseLibrary.exercise(id: exerciseID) }
}

public struct ProgramSession: Codable, Hashable, Identifiable, Sendable {
    public var id: String { name }
    public let name: String
    public let trainingType: TrainingType
    public var items: [Prescription]

    public init(_ name: String, type: TrainingType, items: [Prescription]) {
        self.name = name
        self.trainingType = type
        self.items = items
    }
}

public struct ProgramTemplate: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let summary: String
    public let trainingType: TrainingType
    public let level: ProgramLevel
    public let weeks: Int
    public let daysPerWeek: Int
    public let locations: [TrainingLocation]
    public let progression: String
    /// A lighter week every this many weeks; nil for no planned deload.
    public let deloadEvery: Int?
    public let sessions: [ProgramSession]

    public init(
        id: String, name: String, summary: String, type: TrainingType, level: ProgramLevel, weeks: Int,
        daysPerWeek: Int, locations: [TrainingLocation], progression: String, deloadEvery: Int?,
        sessions: [ProgramSession]
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.trainingType = type
        self.level = level
        self.weeks = weeks
        self.daysPerWeek = daysPerWeek
        self.locations = locations
        self.progression = progression
        self.deloadEvery = deloadEvery
        self.sessions = sessions
    }

    /// The session planned for `date`, or nil on a rest day. Training days are
    /// spread through the week; sessions rotate in order.
    public func session(on date: Date, calendar: Calendar = .current) -> ProgramSession? {
        guard !sessions.isEmpty else { return nil }
        let days = Schedule.trainingWeekdays(daysPerWeek)
        let weekday = calendar.component(.weekday, from: date)
        guard let index = days.firstIndex(of: weekday) else { return nil }
        return sessions[index % sessions.count]
    }
}

public enum Schedule {
    /// Calendar weekdays (1 = Sunday) for a number of training days, spread
    /// so that rest days fall between sessions where possible.
    public static func trainingWeekdays(_ days: Int) -> [Int] {
        switch max(1, min(7, days)) {
        case 1: [4]
        case 2: [2, 5]
        case 3: [2, 4, 6]
        case 4: [2, 3, 5, 6]
        case 5: [2, 3, 4, 6, 7]
        case 6: [2, 3, 4, 5, 6, 7]
        default: [1, 2, 3, 4, 5, 6, 7]
        }
    }
}
