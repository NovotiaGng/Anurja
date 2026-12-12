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
        case .power, .strength, .hypertrophy, .muscularEndurance, .plyometrics, .calisthenics, .coreStability, .returnToTraining, .olderAdult: .setsRepsLoad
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
        case .power, .strength, .hypertrophy, .muscularEndurance, .calisthenics, .coreStability, .functional, .olderAdult, .returnToTraining, .fatLoss: true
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

    public init(_ exerciseID: String, sets: Int, reps: String, target: String? = nil, rest: Int = 90, tempo: String? = nil) {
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

    public init(id: String, name: String, summary: String, type: TrainingType, level: ProgramLevel, weeks: Int, daysPerWeek: Int, locations: [TrainingLocation], progression: String, deloadEvery: Int?, sessions: [ProgramSession]) {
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

public enum ProgramLibrary {
    public static func program(id: String) -> ProgramTemplate? {
        all.first { $0.id == id }
    }

    private static let standardProgression = "Add a little load when you complete every target rep with good form. If a set feels like more than RPE 8, keep the load the same next time."

    /// Ready-made programs (spec 6.3). Coaches edit and add their own in Phase 5.
    public static let all: [ProgramTemplate] = [
        ProgramTemplate(id: "beginner_full_body", name: "Beginner full body", summary: "Three short whole-body sessions a week to learn the main movements.", type: .strength, level: .beginner, weeks: 8, daysPerWeek: 3, locations: [.fullGym],
                        progression: standardProgression, deloadEvery: 4, sessions: [
                            ProgramSession("Full body A", type: .strength, items: [Prescription("goblet_squat", sets: 3, reps: "8–10", target: "RPE 6–7"), Prescription("chest_press", sets: 3, reps: "8–10", target: "RPE 6–7"), Prescription("seated_cable_row", sets: 3, reps: "10"), Prescription("glute_bridge", sets: 2, reps: "12"), Prescription("plank", sets: 2, reps: "30 s", rest: 60)]),
                            ProgramSession("Full body B", type: .strength, items: [Prescription("leg_press", sets: 3, reps: "10", target: "RPE 6–7"), Prescription("lat_pulldown", sets: 3, reps: "10"), Prescription("dumbbell_bench_press", sets: 3, reps: "8–10"), Prescription("romanian_deadlift", sets: 2, reps: "10", target: "Light"), Prescription("dead_bug", sets: 2, reps: "8 each side", rest: 60)])
                        ]),
        ProgramTemplate(id: "upper_lower", name: "Upper-lower split", summary: "Four sessions a week alternating upper and lower body.", type: .strength, level: .intermediate, weeks: 10, daysPerWeek: 4, locations: [.fullGym],
                        progression: standardProgression, deloadEvery: 5, sessions: [
                            ProgramSession("Upper 1", type: .strength, items: [Prescription("bench_press", sets: 4, reps: "5–6", target: "RPE 7–8", rest: 150), Prescription("barbell_row", sets: 4, reps: "6–8", rest: 120), Prescription("overhead_press", sets: 3, reps: "8"), Prescription("lat_pulldown", sets: 3, reps: "10"), Prescription("face_pull", sets: 2, reps: "15", rest: 60)]),
                            ProgramSession("Lower 1", type: .strength, items: [Prescription("back_squat", sets: 4, reps: "5–6", target: "RPE 7–8", rest: 180), Prescription("romanian_deadlift", sets: 3, reps: "8", rest: 120), Prescription("split_squat", sets: 3, reps: "10 each leg"), Prescription("leg_curl", sets: 2, reps: "12"), Prescription("calf_raise", sets: 3, reps: "12", rest: 60)]),
                            ProgramSession("Upper 2", type: .hypertrophy, items: [Prescription("dumbbell_bench_press", sets: 3, reps: "8–10"), Prescription("pull_up", sets: 3, reps: "6–8"), Prescription("machine_shoulder_press", sets: 3, reps: "10"), Prescription("dumbbell_row", sets: 3, reps: "10"), Prescription("bicep_curl", sets: 2, reps: "12", rest: 60), Prescription("triceps_pushdown", sets: 2, reps: "12", rest: 60)]),
                            ProgramSession("Lower 2", type: .hypertrophy, items: [Prescription("deadlift", sets: 3, reps: "4–5", target: "RPE 7", rest: 180), Prescription("leg_press", sets: 3, reps: "10"), Prescription("hip_thrust", sets: 3, reps: "10"), Prescription("leg_extension", sets: 2, reps: "12", rest: 60), Prescription("side_plank", sets: 2, reps: "30 s each side", rest: 60)])
                        ]),
        ProgramTemplate(id: "push_pull_legs", name: "Push-pull-legs", summary: "Six sessions a week for experienced lifters building muscle.", type: .hypertrophy, level: .advanced, weeks: 12, daysPerWeek: 6, locations: [.fullGym],
                        progression: standardProgression, deloadEvery: 6, sessions: [
                            ProgramSession("Push", type: .hypertrophy, items: [Prescription("bench_press", sets: 4, reps: "6–8", target: "RPE 8", rest: 150), Prescription("overhead_press", sets: 3, reps: "8–10"), Prescription("dumbbell_bench_press", sets: 3, reps: "10–12"), Prescription("lateral_raise", sets: 3, reps: "12–15", rest: 60), Prescription("triceps_pushdown", sets: 3, reps: "12", rest: 60)]),
                            ProgramSession("Pull", type: .hypertrophy, items: [Prescription("pull_up", sets: 4, reps: "6–10"), Prescription("barbell_row", sets: 3, reps: "8"), Prescription("seated_cable_row", sets: 3, reps: "10–12"), Prescription("face_pull", sets: 3, reps: "15", rest: 60), Prescription("bicep_curl", sets: 3, reps: "10–12", rest: 60)]),
                            ProgramSession("Legs", type: .hypertrophy, items: [Prescription("back_squat", sets: 4, reps: "6–8", target: "RPE 8", rest: 180), Prescription("romanian_deadlift", sets: 3, reps: "8–10", rest: 120), Prescription("leg_press", sets: 3, reps: "12"), Prescription("leg_curl", sets: 3, reps: "12"), Prescription("calf_raise", sets: 4, reps: "12–15", rest: 60)])
                        ]),
        ProgramTemplate(id: "powerlifting_12_week", name: "12-week powerlifting block", summary: "Squat, bench press and deadlift with accessory work, building to a peak.", type: .strength, level: .advanced, weeks: 12, daysPerWeek: 4, locations: [.fullGym],
                        progression: "Weeks 1–4 build volume at RPE 7, weeks 5–8 raise intensity at RPE 8, weeks 9–11 peak with heavy singles and doubles, week 12 tapers. Your coach can change every target.", deloadEvery: 4, sessions: [
                            ProgramSession("Squat focus", type: .strength, items: [Prescription("back_squat", sets: 5, reps: "4", target: "RPE 7–8", rest: 240), Prescription("romanian_deadlift", sets: 3, reps: "6", rest: 150), Prescription("split_squat", sets: 3, reps: "8 each leg"), Prescription("plank", sets: 3, reps: "40 s", rest: 60)]),
                            ProgramSession("Bench focus", type: .strength, items: [Prescription("bench_press", sets: 5, reps: "4", target: "RPE 7–8", rest: 210), Prescription("barbell_row", sets: 4, reps: "6", rest: 120), Prescription("overhead_press", sets: 3, reps: "6"), Prescription("triceps_pushdown", sets: 3, reps: "10", rest: 60)]),
                            ProgramSession("Deadlift focus", type: .strength, items: [Prescription("deadlift", sets: 4, reps: "3", target: "RPE 7–8", rest: 240), Prescription("back_squat", sets: 3, reps: "6", target: "RPE 6", rest: 180), Prescription("pull_up", sets: 3, reps: "6–8"), Prescription("farmer_carry", sets: 3, reps: "30 m", rest: 90)]),
                            ProgramSession("Bench volume", type: .hypertrophy, items: [Prescription("bench_press", sets: 4, reps: "8", target: "RPE 7", rest: 150), Prescription("dumbbell_row", sets: 3, reps: "10"), Prescription("dumbbell_bench_press", sets: 3, reps: "10"), Prescription("face_pull", sets: 3, reps: "15", rest: 60)])
                        ]),
        ProgramTemplate(id: "power_speed_block", name: "Power and speed block", summary: "For sprinters and jumpers: explosive lifts, jumps and sprint work with full recovery.", type: .power, level: .intermediate, weeks: 6, daysPerWeek: 3, locations: [.fullGym],
                        progression: "Low reps moved with maximum intent and long rest. Jumps and throws rise by no more than about 10% a week. Beginners start with the simpler versions.", deloadEvery: 3, sessions: [
                            ProgramSession("Power A", type: .power, items: [Prescription("hang_clean", sets: 5, reps: "3", target: "Fast, crisp reps", rest: 180), Prescription("box_jump", sets: 4, reps: "3", rest: 120), Prescription("back_squat", sets: 4, reps: "3", target: "RPE 7", rest: 180), Prescription("nordic_curl", sets: 3, reps: "4")]),
                            ProgramSession("Speed", type: .speedAgility, items: [Prescription("bounding", sets: 4, reps: "20 m", rest: 120), Prescription("sled_push", sets: 5, reps: "15 m", rest: 150), Prescription("lateral_bound", sets: 3, reps: "5 each side")]),
                            ProgramSession("Power B", type: .power, items: [Prescription("power_clean", sets: 5, reps: "2", target: "Speed felt: fast", rest: 180), Prescription("depth_jump", sets: 3, reps: "4", rest: 150), Prescription("med_ball_rotational_throw", sets: 3, reps: "5 each side"), Prescription("trap_bar_deadlift", sets: 3, reps: "4", target: "RPE 7", rest: 180)])
                        ]),
        ProgramTemplate(id: "home_minimal", name: "Home and minimal equipment", summary: "Three sessions with bodyweight, a band and a pair of dumbbells.", type: .calisthenics, level: .beginner, weeks: 8, daysPerWeek: 3, locations: [.home, .minimalEquipment],
                        progression: "Add reps first, then move to a harder version of the exercise, such as from incline to floor push-ups.", deloadEvery: 4, sessions: [
                            ProgramSession("Home A", type: .calisthenics, items: [Prescription("bodyweight_squat", sets: 3, reps: "12"), Prescription("push_up", sets: 3, reps: "6–12", target: "Use an incline if needed"), Prescription("band_row", sets: 3, reps: "12"), Prescription("glute_bridge", sets: 3, reps: "15"), Prescription("plank", sets: 3, reps: "30 s", rest: 60)]),
                            ProgramSession("Home B", type: .calisthenics, items: [Prescription("split_squat", sets: 3, reps: "10 each leg"), Prescription("dumbbell_row", sets: 3, reps: "10"), Prescription("overhead_press", sets: 3, reps: "10", target: "Light dumbbells"), Prescription("dead_bug", sets: 3, reps: "8 each side", rest: 60)]),
                            ProgramSession("Home C", type: .functional, items: [Prescription("goblet_squat", sets: 3, reps: "12"), Prescription("burpee", sets: 3, reps: "8"), Prescription("calf_raise", sets: 3, reps: "15"), Prescription("side_plank", sets: 2, reps: "20 s each side", rest: 60)])
                        ]),
        ProgramTemplate(id: "aerobic_base", name: "Stamina builder", summary: "Easy, steady cardio that builds gradually, with one interval day.", type: .aerobicEndurance, level: .beginner, weeks: 8, daysPerWeek: 3, locations: [.fullGym, .home, .minimalEquipment],
                        progression: "Add about 5 minutes to the longest session each week. Keep easy sessions at a pace where you can still talk.", deloadEvery: 4, sessions: [
                            ProgramSession("Easy cardio", type: .aerobicEndurance, items: [Prescription("brisk_walk", sets: 1, reps: "30 min", target: "Conversational pace", rest: 0)]),
                            ProgramSession("Intervals", type: .hiit, items: [Prescription("stationary_bike", sets: 6, reps: "1 min hard", target: "2 min easy between", rest: 120)]),
                            ProgramSession("Longer easy session", type: .aerobicEndurance, items: [Prescription("outdoor_run", sets: 1, reps: "35 min", target: "Walk breaks are fine", rest: 0)])
                        ]),
        ProgramTemplate(id: "fat_loss_mix", name: "Fat loss: strength and cardio", summary: "Strength to keep muscle, cardio and daily steps for steady, sustainable progress.", type: .fatLoss, level: .beginner, weeks: 12, daysPerWeek: 4, locations: [.fullGym],
                        progression: standardProgression, deloadEvery: 4, sessions: [
                            ProgramSession("Strength circuit", type: .functional, items: [Prescription("goblet_squat", sets: 3, reps: "10"), Prescription("dumbbell_row", sets: 3, reps: "10"), Prescription("push_up", sets: 3, reps: "8–12"), Prescription("kettlebell_swing", sets: 3, reps: "12")]),
                            ProgramSession("Steady cardio", type: .aerobicEndurance, items: [Prescription("cross_trainer_session", sets: 1, reps: "30 min", target: "Moderate effort", rest: 0)]),
                            ProgramSession("Lower and core", type: .strength, items: [Prescription("leg_press", sets: 3, reps: "12"), Prescription("romanian_deadlift", sets: 3, reps: "10"), Prescription("walking_lunge", sets: 2, reps: "10 each leg"), Prescription("plank", sets: 3, reps: "30 s", rest: 60)]),
                            ProgramSession("Intervals", type: .hiit, items: [Prescription("rowing_machine", sets: 8, reps: "30 s hard", target: "90 s easy between", rest: 90)])
                        ]),
        ProgramTemplate(id: "move_better", name: "Move better", summary: "Mobility, core and balance for joints that feel good every day.", type: .mobility, level: .beginner, weeks: 6, daysPerWeek: 3, locations: [.fullGym, .home, .minimalEquipment],
                        progression: "Stay in a comfortable range and add time or reps slowly.", deloadEvery: nil, sessions: [
                            ProgramSession("Mobility and core", type: .mobility, items: [Prescription("hip_mobility_flow", sets: 1, reps: "10 min", rest: 0), Prescription("thoracic_rotation", sets: 2, reps: "8 each side", rest: 30), Prescription("dead_bug", sets: 2, reps: "8 each side", rest: 45), Prescription("glute_bridge", sets: 2, reps: "12", rest: 45)]),
                            ProgramSession("Balance and breathing", type: .mindBody, items: [Prescription("single_leg_balance", sets: 3, reps: "30 s each leg", rest: 30), Prescription("side_plank", sets: 2, reps: "20 s each side", rest: 45), Prescription("box_breathing", sets: 1, reps: "5 min", rest: 0)])
                        ]),
        ProgramTemplate(id: "gentle_start", name: "Gentle start", summary: "Short, easy sessions that build strength, balance and walking. Suits older adults, people returning after a long break, and anyone advised to take it slowly.", type: .olderAdult, level: .beginner, weeks: 8, daysPerWeek: 2, locations: [.fullGym, .home, .minimalEquipment],
                        progression: "Add one or two reps at a time. If anything hurts, stop and speak to your doctor or physiotherapist.", deloadEvery: nil, sessions: [
                            ProgramSession("Strength and balance", type: .olderAdult, items: [Prescription("sit_to_stand", sets: 2, reps: "8", rest: 90), Prescription("band_row", sets: 2, reps: "10"), Prescription("single_leg_balance", sets: 2, reps: "20 s each leg", rest: 45), Prescription("glute_bridge", sets: 2, reps: "8")]),
                            ProgramSession("Walk and mobility", type: .olderAdult, items: [Prescription("brisk_walk", sets: 1, reps: "15–20 min", target: "Comfortable pace", rest: 0), Prescription("hip_mobility_flow", sets: 1, reps: "8 min", rest: 0)])
                        ])
    ]
}
