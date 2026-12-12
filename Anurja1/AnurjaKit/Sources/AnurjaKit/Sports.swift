import Foundation

/// Session types every sport profile can use (spec 5.1).
public enum SessionType: String, Codable, CaseIterable, Identifiable, Sendable {
    case technique, strength, conditioning, skillDrills, matchOrCompetition, recovery

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .technique: "Technique"
        case .strength: "Strength"
        case .conditioning: "Conditioning"
        case .skillDrills: "Skill drills"
        case .matchOrCompetition: "Match or competition"
        case .recovery: "Recovery"
        }
    }
}

/// The closest Apple Health workout type for a sport (spec 10.6). The names
/// follow `HKWorkoutActivityType`; Phase 5 maps them to HealthKit and checks
/// them against Apple's current list.
public enum HealthWorkoutType: String, Codable, Sendable {
    case trackAndField, running, archery, badminton, basketball, cricket, cycling
    case swimming, volleyball, yoga, soccer, martialArts, kickboxing
    case traditionalStrengthTraining, jumpRope, equestrianSports, other
}

/// How load is counted beyond session load (spec 5.1, 5.3).
public enum WorkloadUnit: String, Codable, Sendable {
    case sessionLoadOnly, throwCount, ballsBowled, rounds, jumps, arrows, distance

    public var name: String {
        switch self {
        case .sessionLoadOnly: "Session load"
        case .throwCount: "Throws"
        case .ballsBowled: "Balls bowled"
        case .rounds: "Rounds"
        case .jumps: "Jumps"
        case .arrows: "Arrows"
        case .distance: "Distance"
        }
    }
}

/// Sport-specific care rules (spec 5.3).
public enum CareRule: String, Codable, Sendable {
    /// Warn when the weekly throw or ball count rises too quickly.
    case throwingLoad
    /// Track body weight and hydration, flag rapid changes, never suggest cuts.
    case weightClass
    /// Sleep, stress, resting heart rate and HRV count for more than load.
    case skillAndFocus

    public var guidance: String {
        switch self {
        case .throwingLoad:
            "Throws and balls count as workload. Anurja warns when the weekly total rises too quickly."
        case .weightClass:
            """
            Body weight and hydration are tracked as trends. Rapid changes are flagged. Anurja never suggests \
            dehydration or crash weight cuts.
            """
        case .skillAndFocus:
            """
            Sleep, stress, resting heart rate and heart rate variability carry more weight in readiness than \
            physical load.
            """
        }
    }
}

/// The five season phases (spec 5.1).
public enum SeasonPhase: String, Codable, CaseIterable, Sendable {
    case base, build, preCompetition, competition, recovery

    public var name: String {
        switch self {
        case .base: "Base"
        case .build: "Build"
        case .preCompetition: "Pre-competition"
        case .competition: "Competition"
        case .recovery: "Recovery"
        }
    }
}

/// The version of the bundled sport, training, program and equipment
/// libraries. Raise it whenever their content changes, so saved plans and
/// exports say which library they were built from.
public enum LibraryVersion {
    public static let current = "2026.1"
}

/// A preloaded sport profile (spec 5.2). Coaches shape training through the
/// plan builder; the profiles themselves are bundled and versioned.
public struct SportProfile: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let symbol: String
    public let events: [String]
    public let sessionTypes: [SessionType]
    public let metrics: [String]
    public let loggingModes: [LoggingMode]
    public let workload: WorkloadUnit
    public let careRules: [CareRule]
    public let healthType: HealthWorkoutType
    public let trainingContent: [String]
    /// Exercises from the exercise library that suit this sport.
    public let exerciseIDs: [String]
    public let seasonPhases: [SeasonPhase]

    public init(
        id: String, name: String, symbol: String, events: [String], sessionTypes: [SessionType] = SessionType.allCases,
        metrics: [String], loggingModes: [LoggingMode], workload: WorkloadUnit = .sessionLoadOnly,
        careRules: [CareRule] = [], healthType: HealthWorkoutType, trainingContent: [String],
        exerciseIDs: [String] = [], seasonPhases: [SeasonPhase] = SeasonPhase.allCases
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.events = events
        self.sessionTypes = sessionTypes
        self.metrics = metrics
        self.loggingModes = loggingModes
        self.workload = workload
        self.careRules = careRules
        self.healthType = healthType
        self.trainingContent = trainingContent
        self.exerciseIDs = exerciseIDs
        self.seasonPhases = seasonPhases
    }
}

public enum SportLibrary {
    public static func sport(id: String) -> SportProfile? {
        all.first { $0.id == id }
    }

    /// The starter sports from spec 5.2. Qualifying marks are not included:
    /// they must come from official federation records (spec 5.1).
    public static let all: [SportProfile] = [
        SportProfile(
            id: "athletics_sprints", name: "Athletics: sprints", symbol: "figure.run",
            events: ["100 m", "200 m", "400 m", "4 × 100 m relay", "4 × 400 m relay"],
            metrics: ["Time", "Split times", "Distance", "Repetitions", "Rest", "Heart rate"],
            loggingModes: [.distancePace, .intervals, .setsRepsLoad],
            healthType: .trackAndField,
            trainingContent: [
                "Starts and accelerations", "Flying runs", "Hill sprints", "Plyometrics", "Baton exchanges",
                "Squats and Olympic-style lifts"
            ],
            exerciseIDs: ["back_squat", "power_clean", "box_jump", "bounding", "sled_push", "hang_clean"]),
        SportProfile(
            id: "athletics_middle", name: "Athletics: middle distance", symbol: "figure.run",
            events: ["800 m", "1500 m"],
            metrics: ["Distance", "Pace", "Lap splits", "Heart rate zones", "Weekly distance"],
            loggingModes: [.distancePace, .intervals],
            workload: .distance, healthType: .running,
            trainingContent: ["Intervals", "Tempo runs", "Long runs", "Strides", "Strength and mobility"],
            exerciseIDs: ["split_squat", "calf_raise", "plank", "hip_mobility_flow"]),
        SportProfile(
            id: "athletics_jumps", name: "Athletics: jumps", symbol: "figure.track.and.field",
            events: ["Long jump", "Triple jump"],
            metrics: ["Attempts", "Distance", "Run-up length", "Take-off notes"],
            loggingModes: [.attempts, .distancePace, .setsRepsLoad],
            workload: .jumps, healthType: .trackAndField,
            trainingContent: ["Approach runs", "Bounds", "Box and depth jumps", "Sprint work", "Leg strength"],
            exerciseIDs: ["box_jump", "depth_jump", "bounding", "back_squat", "split_squat"]),
        SportProfile(
            id: "athletics_throws", name: "Athletics: throws", symbol: "figure.track.and.field",
            events: ["Javelin", "Shot put"],
            metrics: ["Throw count", "Distance", "Implement weight", "Arm workload"],
            loggingModes: [.attempts, .setsRepsLoad],
            workload: .throwCount, careRules: [.throwingLoad], healthType: .trackAndField,
            trainingContent: [
                "Technique throws", "Medicine ball throws", "Lifts", "Rotational core work", "Shoulder care"
            ],
            exerciseIDs: [
                "med_ball_rotational_throw", "med_ball_chest_pass", "power_clean", "bench_press",
                "band_external_rotation", "pallof_press"
            ]),
        SportProfile(
            id: "archery", name: "Archery", symbol: "figure.archery", events: ["Recurve", "Compound"],
            metrics: ["Arrows shot", "Score per end", "Distance", "Group size", "Heart rate"],
            loggingModes: [.attempts, .timed],
            workload: .arrows, careRules: [.skillAndFocus], healthType: .archery,
            trainingContent: [
                "Shooting sessions", "Bow strength", "Shoulder and core stability", "Breathing and focus drills"
            ],
            exerciseIDs: ["band_external_rotation", "seated_cable_row", "plank", "box_breathing"]),
        SportProfile(
            id: "badminton", name: "Badminton", symbol: "figure.badminton",
            events: ["Singles", "Doubles", "Mixed doubles"],
            metrics: ["Duration", "Games and scores", "Heart rate", "Jump count"],
            loggingModes: [.match, .intervals, .setsRepsLoad],
            workload: .jumps, healthType: .badminton,
            trainingContent: [
                "Footwork patterns", "Multi-shuttle drills", "Plyometrics", "Shoulder care", "Match play"
            ],
            exerciseIDs: ["lateral_bound", "split_squat", "band_external_rotation", "skipping"]),
        SportProfile(
            id: "basketball", name: "Basketball", symbol: "figure.basketball", events: ["5 × 5", "3 × 3"],
            metrics: ["Minutes", "Scores", "Heart rate", "Sprints", "Jumps", "Shooting results"],
            loggingModes: [.match, .intervals, .setsRepsLoad],
            workload: .jumps, healthType: .basketball,
            trainingContent: ["Shooting drills", "Agility", "Plyometrics", "Strength", "Game play"],
            exerciseIDs: ["box_jump", "trap_bar_deadlift", "lateral_bound", "goblet_squat"]),
        SportProfile(
            id: "chess", name: "Chess", symbol: "checkerboard.rectangle", events: ["Classical", "Rapid", "Blitz"],
            sessionTypes: [.technique, .skillDrills, .matchOrCompetition, .conditioning, .recovery],
            metrics: ["Games", "Hours of play and study", "Rating", "Sleep and stress trends"],
            loggingModes: [.timed, .match],
            careRules: [.skillAndFocus], healthType: .other,
            trainingContent: ["Study blocks", "Timed games", "Aerobic fitness", "Focus and recovery routines"],
            exerciseIDs: ["box_breathing", "treadmill_run", "stationary_bike"]),
        SportProfile(
            id: "cricket", name: "Cricket", symbol: "figure.cricket", events: ["Test", "One-day", "T20"],
            metrics: ["Balls bowled", "Batting minutes", "Sprints", "Throws", "Heart rate"],
            loggingModes: [.match, .setsRepsLoad, .intervals],
            workload: .ballsBowled, careRules: [.throwingLoad], healthType: .cricket,
            trainingContent: ["Nets", "Fielding drills", "Throwing programme", "Bowling load management", "Strength"],
            exerciseIDs: ["med_ball_rotational_throw", "band_external_rotation", "romanian_deadlift", "split_squat"]),
        SportProfile(
            id: "cycling", name: "Cycling", symbol: "figure.outdoor.cycle", events: ["Road race", "Time trial"],
            metrics: ["Distance", "Speed", "Power", "Cadence", "Heart rate", "Elevation"],
            loggingModes: [.distancePace, .intervals],
            workload: .distance, healthType: .cycling,
            trainingContent: ["Endurance rides", "Intervals", "Time trials", "Leg strength and core work"],
            exerciseIDs: ["stationary_bike", "back_squat", "leg_press", "plank"]),
        SportProfile(
            id: "diving", name: "Diving", symbol: "figure.pool.swim",
            events: ["1 m springboard", "3 m springboard", "10 m platform"],
            metrics: ["Dives", "Dive type and difficulty", "Scores", "Board or platform height"],
            loggingModes: [.attempts, .timed],
            healthType: .other,
            trainingContent: ["Dry-land and trampoline work", "Flexibility", "Core", "Plyometrics", "Pool sessions"],
            exerciseIDs: ["hollow_hold", "box_jump", "hip_mobility_flow", "plank"]),
        SportProfile(
            id: "equestrian", name: "Equestrian", symbol: "figure.equestrian.sports",
            events: ["Dressage", "Show jumping", "Eventing"],
            metrics: ["Ride time", "Discipline", "Penalties or scores", "Heart rate"], loggingModes: [.timed],
            careRules: [.skillAndFocus], healthType: .equestrianSports,
            trainingContent: ["Riding sessions", "Balance", "Core strength", "Flexibility", "Fitness conditioning"],
            exerciseIDs: ["plank", "side_plank", "glute_bridge", "hip_mobility_flow"]),
        SportProfile(
            id: "football", name: "Football", symbol: "figure.soccer", events: ["11-a-side", "Futsal"],
            metrics: ["Match minutes", "Distance", "Sprints", "Heart rate"],
            loggingModes: [.match, .distancePace, .intervals, .setsRepsLoad],
            healthType: .soccer, trainingContent: ["Small-sided games", "Speed and agility", "Endurance", "Strength"],
            exerciseIDs: ["nordic_curl", "split_squat", "lateral_bound", "trap_bar_deadlift"]),
        SportProfile(
            id: "karate", name: "Karate", symbol: "figure.martial.arts", events: ["Kata", "Kumite"],
            metrics: ["Rounds", "Duration", "Drills", "Sparring", "Body weight", "Heart rate"],
            loggingModes: [.intervals, .timed],
            workload: .rounds, careRules: [.weightClass], healthType: .martialArts,
            trainingContent: ["Kata and kumite practice", "Speed and power drills", "Conditioning", "Flexibility"],
            exerciseIDs: ["jump_squat", "plank", "hip_mobility_flow", "skipping"]),
        SportProfile(
            id: "kickboxing", name: "Kickboxing", symbol: "figure.kickboxing",
            events: ["Full contact", "Low kick", "K-1"],
            metrics: ["Rounds", "Round length", "Heart rate", "Sparring", "Body weight"], loggingModes: [.intervals],
            workload: .rounds, careRules: [.weightClass], healthType: .kickboxing,
            trainingContent: ["Bag and pad work", "Footwork", "Sparring rounds", "Conditioning"],
            exerciseIDs: ["battle_rope_waves", "skipping", "push_up", "pallof_press"]),
        SportProfile(
            id: "powerlifting", name: "Powerlifting", symbol: "figure.strengthtraining.traditional",
            events: ["Squat", "Bench press", "Deadlift", "Total"],
            metrics: ["Sets", "Reps", "Load", "RPE", "Estimated one-rep max", "Body weight"],
            loggingModes: [.setsRepsLoad],
            careRules: [.weightClass], healthType: .traditionalStrengthTraining,
            trainingContent: ["Squat, bench press and deadlift programmes", "Accessory work", "Peaking blocks"],
            exerciseIDs: ["back_squat", "bench_press", "deadlift", "romanian_deadlift", "barbell_row", "overhead_press"]
        ),
        SportProfile(
            id: "rope_skipping", name: "Rope skipping", symbol: "figure.jumprope",
            events: ["Speed", "Endurance", "Freestyle"],
            metrics: ["Duration", "Jump count", "Jumps per minute", "Heart rate"], loggingModes: [.intervals, .timed],
            workload: .jumps, healthType: .jumpRope,
            trainingContent: ["Speed and endurance sets", "Double-unders", "Footwork variations"],
            exerciseIDs: ["skipping", "calf_raise", "plank"]),
        SportProfile(
            id: "silambam", name: "Silambam", symbol: "figure.martial.arts", events: ["Forms", "Bouts"],
            metrics: ["Duration", "Forms practised", "Bout rounds", "Heart rate"], loggingModes: [.intervals, .timed],
            workload: .rounds, healthType: .martialArts,
            trainingContent: ["Staff and footwork drills", "Forms", "Bouts", "Flexibility and endurance"],
            exerciseIDs: ["pallof_press", "split_squat", "hip_mobility_flow"]),
        SportProfile(
            id: "swimming", name: "Swimming", symbol: "figure.pool.swim",
            events: ["Freestyle", "Backstroke", "Breaststroke", "Butterfly", "Individual medley"],
            metrics: ["Distance", "Laps", "Stroke", "Pace per 100 m", "Stroke rate", "Heart rate"],
            loggingModes: [.poolLaps, .setsRepsLoad],
            workload: .distance, healthType: .swimming,
            trainingContent: ["Set-based pool sessions", "Drills", "Intervals", "Dry-land strength"],
            exerciseIDs: ["rowing_machine", "ski_erg", "lat_pulldown", "band_external_rotation"]),
        SportProfile(
            id: "volleyball", name: "Volleyball", symbol: "figure.volleyball", events: ["Indoor", "Beach"],
            metrics: ["Match minutes", "Sets", "Jump count", "Heart rate"], loggingModes: [.match, .setsRepsLoad],
            workload: .jumps, healthType: .volleyball,
            trainingContent: ["Jump training", "Spiking and serving drills", "Shoulder care", "Game play"],
            exerciseIDs: ["box_jump", "jump_squat", "band_external_rotation", "overhead_press"]),
        SportProfile(
            id: "yoga", name: "Yoga", symbol: "figure.yoga", events: ["Hatha", "Vinyasa", "Ashtanga", "Restorative"],
            sessionTypes: [.technique, .skillDrills, .recovery],
            metrics: ["Duration", "Style", "Sequence", "Breathing rate", "Heart rate variability"],
            loggingModes: [.timed],
            careRules: [.skillAndFocus], healthType: .yoga,
            trainingContent: ["Flows and sequences", "Breathing practice", "Mobility and recovery sessions"],
            exerciseIDs: ["hip_mobility_flow", "box_breathing", "glute_bridge"])
    ]
}
