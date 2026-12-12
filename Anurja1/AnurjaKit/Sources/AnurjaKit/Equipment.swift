import Foundation

public enum EquipmentCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case freeWeights, racksAndBenches, cableStations, selectorisedMachines, plateLoadedMachines, cardioMachines, functionalGear, bodyweight

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .freeWeights: "Free weights"
        case .racksAndBenches: "Racks and benches"
        case .cableStations: "Cable stations"
        case .selectorisedMachines: "Selectorised machines"
        case .plateLoadedMachines: "Plate-loaded machines"
        case .cardioMachines: "Cardio machines"
        case .functionalGear: "Functional gear"
        case .bodyweight: "No equipment"
        }
    }
}

/// How a piece of equipment can send data (spec 8.2). `.none` means it is
/// covered by the library and quick logging only.
public enum EquipmentConnectivity: String, Codable, Sendable {
    case none, gymKitOrFTMS, bluetoothSensor, vendorAPI

    public var name: String {
        switch self {
        case .none: "Logged by hand or detected by camera and watch"
        case .gymKitOrFTMS: "GymKit or Bluetooth fitness machine, where the model supports it"
        case .bluetoothSensor: "Bluetooth sensor"
        case .vendorAPI: "Manufacturer integration, where offered"
        }
    }
}

public struct Equipment: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let category: EquipmentCategory
    public let symbol: String
    public let connectivity: EquipmentConnectivity

    public init(id: String, name: String, category: EquipmentCategory, symbol: String, connectivity: EquipmentConnectivity = .none) {
        self.id = id
        self.name = name
        self.category = category
        self.symbol = symbol
        self.connectivity = connectivity
    }
}

public enum MovementPattern: String, Codable, CaseIterable, Sendable {
    case push, pull, hinge, squat, lunge, carry, rotate, brace, jump, gait, mobility, breathing

    public var name: String {
        switch self {
        case .push: "Push"
        case .pull: "Pull"
        case .hinge: "Hinge"
        case .squat: "Squat"
        case .lunge: "Lunge"
        case .carry: "Carry"
        case .rotate: "Rotate"
        case .brace: "Brace"
        case .jump: "Jump"
        case .gait: "Run, ride or row"
        case .mobility: "Mobility"
        case .breathing: "Breathing"
        }
    }
}

public enum Muscle: String, Codable, CaseIterable, Sendable {
    case chest, back, shoulders, biceps, triceps, forearms, core, glutes, quadriceps, hamstrings, calves, hipFlexors, adductors, heartAndLungs

    public var name: String {
        switch self {
        case .chest: "Chest"
        case .back: "Back"
        case .shoulders: "Shoulders"
        case .biceps: "Biceps"
        case .triceps: "Triceps"
        case .forearms: "Forearms"
        case .core: "Core"
        case .glutes: "Glutes"
        case .quadriceps: "Quadriceps"
        case .hamstrings: "Hamstrings"
        case .calves: "Calves"
        case .hipFlexors: "Hip flexors"
        case .adductors: "Adductors"
        case .heartAndLungs: "Heart and lungs"
        }
    }
}

public enum ExerciseMetric: String, Codable, CaseIterable, Sendable {
    case sets, reps, load, time, distance, power

    public var name: String {
        switch self {
        case .sets: "Sets"
        case .reps: "Reps"
        case .load: "Load"
        case .time: "Time"
        case .distance: "Distance"
        case .power: "Power"
        }
    }
}

/// Camera placement for detection (spec 8.6, "Setup guidance in the app").
public struct CameraSetup: Codable, Hashable, Sendable {
    public enum View: String, Codable, Sendable {
        case side, front, diagonal

        public var name: String {
            switch self {
            case .side: "Side view"
            case .front: "Front view"
            case .diagonal: "Diagonal view, about 45°"
            }
        }
    }

    public let view: View
    public let distanceMetres: Double
    public let heightNote: String
    public let tip: String

    public init(view: View, distanceMetres: Double, heightNote: String = "Phone at hip height", tip: String) {
        self.view = view
        self.distanceMetres = distanceMetres
        self.heightNote = heightNote
        self.tip = tip
    }
}

public struct Exercise: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let equipmentIDs: [String]
    public let primary: [Muscle]
    public let secondary: [Muscle]
    public let pattern: MovementPattern
    public let sportRelevance: [String]
    public let cues: [String]
    public let metrics: [ExerciseMetric]
    public let variations: [String]
    /// Present for the small first set of exercises that camera and watch
    /// detection will support (spec 8.6, "Limits to be honest about").
    public let camera: CameraSetup?
    /// Explosive work (spec 6.2): weekly increases are capped and beginners
    /// start on simpler versions.
    public let isExplosive: Bool

    public init(id: String, name: String, equipment: [String], primary: [Muscle], secondary: [Muscle] = [], pattern: MovementPattern, sports: [String] = [], cues: [String], metrics: [ExerciseMetric] = [.sets, .reps, .load], variations: [String] = [], camera: CameraSetup? = nil, explosive: Bool = false) {
        self.id = id
        self.name = name
        self.equipmentIDs = equipment
        self.primary = primary
        self.secondary = secondary
        self.pattern = pattern
        self.sportRelevance = sports
        self.cues = cues
        self.metrics = metrics
        self.variations = variations
        self.camera = camera
        self.isExplosive = explosive
    }
}

public enum EquipmentLibrary {
    public static func equipment(id: String) -> Equipment? {
        all.first { $0.id == id }
    }

    /// Every exercise possible on a piece of equipment (spec 8.1).
    public static func exercises(on equipmentID: String) -> [Exercise] {
        ExerciseLibrary.all.filter { $0.equipmentIDs.contains(equipmentID) }
    }

    public static let all: [Equipment] = [
        Equipment(id: "barbell", name: "Barbell and plates", category: .freeWeights, symbol: "dumbbell"),
        Equipment(id: "dumbbells", name: "Dumbbells", category: .freeWeights, symbol: "dumbbell.fill"),
        Equipment(id: "kettlebell", name: "Kettlebell", category: .freeWeights, symbol: "scalemass"),
        Equipment(id: "trap_bar", name: "Trap bar", category: .freeWeights, symbol: "hexagon"),
        Equipment(id: "squat_rack", name: "Squat rack", category: .racksAndBenches, symbol: "square.stack.3d.up"),
        Equipment(id: "flat_bench", name: "Flat bench", category: .racksAndBenches, symbol: "rectangle.portrait"),
        Equipment(id: "adjustable_bench", name: "Adjustable bench", category: .racksAndBenches, symbol: "rectangle.portrait.on.rectangle.portrait"),
        Equipment(id: "lifting_platform", name: "Lifting platform", category: .racksAndBenches, symbol: "square.dashed"),
        Equipment(id: "pull_up_bar", name: "Pull-up bar", category: .racksAndBenches, symbol: "figure.climbing"),
        Equipment(id: "cable_station", name: "Cable station", category: .cableStations, symbol: "cable.connector"),
        Equipment(id: "lat_pulldown_machine", name: "Lat pulldown", category: .selectorisedMachines, symbol: "arrow.down.to.line"),
        Equipment(id: "seated_row_machine", name: "Seated row", category: .selectorisedMachines, symbol: "arrow.left.to.line"),
        Equipment(id: "chest_press_machine", name: "Chest press", category: .selectorisedMachines, symbol: "arrow.right.to.line"),
        Equipment(id: "shoulder_press_machine", name: "Shoulder press", category: .selectorisedMachines, symbol: "arrow.up.to.line"),
        Equipment(id: "leg_curl_machine", name: "Leg curl", category: .selectorisedMachines, symbol: "arrow.uturn.down"),
        Equipment(id: "leg_extension_machine", name: "Leg extension", category: .selectorisedMachines, symbol: "arrow.uturn.up"),
        Equipment(id: "leg_press", name: "Leg press", category: .plateLoadedMachines, symbol: "arrow.up.forward"),
        Equipment(id: "hack_squat", name: "Hack squat", category: .plateLoadedMachines, symbol: "arrow.up.and.down"),
        Equipment(id: "treadmill", name: "Treadmill", category: .cardioMachines, symbol: "figure.run.treadmill", connectivity: .gymKitOrFTMS),
        Equipment(id: "exercise_bike", name: "Exercise bike", category: .cardioMachines, symbol: "figure.indoor.cycle", connectivity: .gymKitOrFTMS),
        Equipment(id: "rower", name: "Rower", category: .cardioMachines, symbol: "figure.rower", connectivity: .gymKitOrFTMS),
        Equipment(id: "ski_erg_machine", name: "Ski erg", category: .cardioMachines, symbol: "figure.skiing.crosscountry", connectivity: .gymKitOrFTMS),
        Equipment(id: "cross_trainer", name: "Cross-trainer", category: .cardioMachines, symbol: "figure.elliptical", connectivity: .gymKitOrFTMS),
        Equipment(id: "stair_climber", name: "Stair climber", category: .cardioMachines, symbol: "figure.stair.stepper", connectivity: .gymKitOrFTMS),
        Equipment(id: "battle_ropes", name: "Battle ropes", category: .functionalGear, symbol: "water.waves"),
        Equipment(id: "sled", name: "Sled", category: .functionalGear, symbol: "arrow.forward.square"),
        Equipment(id: "plyo_box", name: "Plyo box", category: .functionalGear, symbol: "cube"),
        Equipment(id: "resistance_band", name: "Resistance band", category: .functionalGear, symbol: "point.topleft.down.to.point.bottomright.curvepath"),
        Equipment(id: "medicine_ball", name: "Medicine ball", category: .functionalGear, symbol: "circle.fill"),
        Equipment(id: "suspension_trainer", name: "Suspension trainer (TRX)", category: .functionalGear, symbol: "line.diagonal"),
        Equipment(id: "skipping_rope", name: "Skipping rope", category: .functionalGear, symbol: "figure.jumprope"),
        Equipment(id: "exercise_mat", name: "Exercise mat", category: .functionalGear, symbol: "rectangle.fill"),
        Equipment(id: "velocity_sensor", name: "Bar-speed sensor", category: .functionalGear, symbol: "speedometer", connectivity: .bluetoothSensor),
        Equipment(id: "none", name: "Bodyweight only", category: .bodyweight, symbol: "figure.stand")
    ]
}

public enum ExerciseLibrary {
    public static func exercise(id: String) -> Exercise? {
        all.first { $0.id == id }
    }

    /// Equivalent exercises on other equipment that train the same movement
    /// pattern (spec 8.1, "Substitutions").
    public static func substitutes(for exercise: Exercise, excluding unavailable: Set<String> = []) -> [Exercise] {
        all.filter { candidate in
            candidate.id != exercise.id
                && candidate.pattern == exercise.pattern
                && !Set(candidate.primary).isDisjoint(with: exercise.primary)
                && candidate.equipmentIDs.contains { !unavailable.contains($0) }
                && candidate.equipmentIDs != exercise.equipmentIDs
        }
    }

    /// Exercises that camera and watch detection will support first.
    public static var detectable: [Exercise] { all.filter { $0.camera != nil } }

    public static let all: [Exercise] = [
        // Squat
        Exercise(id: "back_squat", name: "Back squat", equipment: ["barbell", "squat_rack"], primary: [.quadriceps, .glutes], secondary: [.hamstrings, .core], pattern: .squat, sports: ["athletics_sprints", "powerlifting"],
                 cues: ["Brace before you descend", "Knees track over toes", "Hips to at least knee height", "Drive up through the whole foot"], variations: ["Box squat", "Pause squat", "Front squat"],
                 camera: CameraSetup(view: .side, distanceMetres: 3, tip: "Stand side-on so the camera sees hips, knees and ankles throughout.")),
        Exercise(id: "goblet_squat", name: "Goblet squat", equipment: ["dumbbells", "kettlebell"], primary: [.quadriceps, .glutes], secondary: [.core], pattern: .squat,
                 cues: ["Hold the weight at your chest", "Elbows inside the knees at the bottom", "Chest stays tall"], variations: ["Heels-raised goblet squat"]),
        Exercise(id: "bodyweight_squat", name: "Bodyweight squat", equipment: ["none"], primary: [.quadriceps, .glutes], pattern: .squat,
                 cues: ["Sit back and down", "Arms forward for balance", "Stand tall at the top"], metrics: [.sets, .reps], variations: ["Squat to box"],
                 camera: CameraSetup(view: .side, distanceMetres: 2.5, tip: "Side view with your whole body in frame.")),
        Exercise(id: "sit_to_stand", name: "Sit to stand", equipment: ["none"], primary: [.quadriceps, .glutes], pattern: .squat, sports: [],
                 cues: ["Feet flat, hip-width apart", "Lean forward slightly, then stand", "Lower with control until you touch the chair"], metrics: [.sets, .reps]),
        Exercise(id: "leg_press", name: "Leg press", equipment: ["leg_press"], primary: [.quadriceps, .glutes], secondary: [.hamstrings], pattern: .squat,
                 cues: ["Lower back stays on the pad", "Knees in line with toes", "Do not lock the knees at the top"]),
        Exercise(id: "hack_squat_exercise", name: "Hack squat", equipment: ["hack_squat"], primary: [.quadriceps], secondary: [.glutes], pattern: .squat,
                 cues: ["Shoulders under the pads", "Control the descent", "Full foot pressure"]),
        Exercise(id: "leg_extension", name: "Leg extension", equipment: ["leg_extension_machine"], primary: [.quadriceps], pattern: .squat,
                 cues: ["Knee in line with the pivot", "Squeeze at the top", "Lower slowly"]),
        // Lunge
        Exercise(id: "split_squat", name: "Split squat", equipment: ["dumbbells", "none"], primary: [.quadriceps, .glutes], secondary: [.adductors], pattern: .lunge, sports: ["athletics_sprints", "football"],
                 cues: ["Long stance", "Front knee over the ankle", "Lower the back knee straight down"], variations: ["Rear-foot elevated split squat"],
                 camera: CameraSetup(view: .side, distanceMetres: 3, tip: "Side view; turn round for the second leg.")),
        Exercise(id: "walking_lunge", name: "Walking lunge", equipment: ["dumbbells", "none"], primary: [.quadriceps, .glutes], pattern: .lunge,
                 cues: ["Step long", "Torso upright", "Push through the front heel"]),
        // Hinge
        Exercise(id: "deadlift", name: "Deadlift", equipment: ["barbell", "lifting_platform"], primary: [.hamstrings, .glutes, .back], secondary: [.forearms, .core], pattern: .hinge, sports: ["powerlifting"],
                 cues: ["Bar over mid-foot", "Push the floor away", "Hips and shoulders rise together", "Lock out with the glutes"], variations: ["Sumo deadlift", "Deficit deadlift"],
                 camera: CameraSetup(view: .side, distanceMetres: 3.5, heightNote: "Phone at knee height", tip: "Side view so the camera sees your back angle.")),
        Exercise(id: "romanian_deadlift", name: "Romanian deadlift", equipment: ["barbell", "dumbbells"], primary: [.hamstrings, .glutes], secondary: [.back], pattern: .hinge,
                 cues: ["Soft knees", "Push the hips back", "Bar stays close to the legs"]),
        Exercise(id: "trap_bar_deadlift", name: "Trap bar deadlift", equipment: ["trap_bar"], primary: [.quadriceps, .glutes, .hamstrings], pattern: .hinge, sports: ["basketball", "football"],
                 cues: ["Stand in the centre", "Chest up", "Drive through the floor"]),
        Exercise(id: "kettlebell_swing", name: "Kettlebell swing", equipment: ["kettlebell"], primary: [.glutes, .hamstrings], secondary: [.core], pattern: .hinge,
                 cues: ["Hike the bell back", "Snap the hips", "Arms are ropes, not levers"], explosive: true),
        Exercise(id: "glute_bridge", name: "Glute bridge", equipment: ["none", "exercise_mat"], primary: [.glutes], secondary: [.hamstrings], pattern: .hinge,
                 cues: ["Feet flat, close to the hips", "Squeeze the glutes to lift", "Ribs down"], metrics: [.sets, .reps]),
        Exercise(id: "hip_thrust", name: "Hip thrust", equipment: ["barbell", "flat_bench"], primary: [.glutes], secondary: [.hamstrings], pattern: .hinge,
                 cues: ["Upper back on the bench", "Chin tucked", "Full hip extension"]),
        Exercise(id: "leg_curl", name: "Leg curl", equipment: ["leg_curl_machine"], primary: [.hamstrings], pattern: .hinge,
                 cues: ["Hips stay down", "Curl fully", "Lower under control"]),
        Exercise(id: "nordic_curl", name: "Nordic curl", equipment: ["none"], primary: [.hamstrings], pattern: .hinge, sports: ["football", "athletics_sprints"],
                 cues: ["Kneel with the ankles held", "Lower as slowly as you can", "Push back up with the hands"], metrics: [.sets, .reps]),
        // Push
        Exercise(id: "bench_press", name: "Bench press", equipment: ["barbell", "flat_bench"], primary: [.chest, .triceps], secondary: [.shoulders], pattern: .push, sports: ["powerlifting", "athletics_throws"],
                 cues: ["Shoulder blades back and down", "Feet planted", "Bar to lower chest", "Press up and slightly back"], variations: ["Close-grip bench press", "Pause bench press"]),
        Exercise(id: "dumbbell_bench_press", name: "Dumbbell bench press", equipment: ["dumbbells", "flat_bench"], primary: [.chest, .triceps], secondary: [.shoulders], pattern: .push,
                 cues: ["Elbows about 45° from the body", "Lower to chest level", "Press together"], variations: ["Incline dumbbell press"]),
        Exercise(id: "chest_press", name: "Machine chest press", equipment: ["chest_press_machine"], primary: [.chest, .triceps], pattern: .push,
                 cues: ["Handles at mid-chest", "Press without locking", "Return slowly"]),
        Exercise(id: "push_up", name: "Push-up", equipment: ["none"], primary: [.chest, .triceps], secondary: [.shoulders, .core], pattern: .push,
                 cues: ["Body in one straight line", "Chest to fist height from the floor", "Elbows about 45°"], metrics: [.sets, .reps], variations: ["Incline push-up", "Knee push-up"],
                 camera: CameraSetup(view: .side, distanceMetres: 2, heightNote: "Phone at floor level", tip: "Side view at floor height so the camera sees elbows and hips.")),
        Exercise(id: "overhead_press", name: "Overhead press", equipment: ["barbell", "dumbbells"], primary: [.shoulders, .triceps], secondary: [.core], pattern: .push, sports: ["powerlifting", "volleyball"],
                 cues: ["Squeeze glutes and stomach", "Press in a straight line", "Head through at the top"],
                 camera: CameraSetup(view: .front, distanceMetres: 2.5, heightNote: "Phone at chest height", tip: "Face the camera with your arms fully in frame overhead.")),
        Exercise(id: "machine_shoulder_press", name: "Machine shoulder press", equipment: ["shoulder_press_machine"], primary: [.shoulders, .triceps], pattern: .push,
                 cues: ["Back against the pad", "Press up smoothly", "Lower to ear height"]),
        Exercise(id: "lateral_raise", name: "Lateral raise", equipment: ["dumbbells", "cable_station"], primary: [.shoulders], pattern: .push,
                 cues: ["Slight elbow bend", "Raise to shoulder height", "Lower slowly"],
                 camera: CameraSetup(view: .front, distanceMetres: 2.5, heightNote: "Phone at chest height", tip: "Face the camera so both arms are visible.")),
        Exercise(id: "triceps_pushdown", name: "Triceps pushdown", equipment: ["cable_station"], primary: [.triceps], pattern: .push,
                 cues: ["Elbows pinned to your sides", "Straighten fully", "Control the return"]),
        // Pull
        Exercise(id: "barbell_row", name: "Barbell row", equipment: ["barbell"], primary: [.back], secondary: [.biceps], pattern: .pull, sports: ["powerlifting"],
                 cues: ["Hinge to about 45°", "Pull to the lower ribs", "No jerking"]),
        Exercise(id: "dumbbell_row", name: "One-arm dumbbell row", equipment: ["dumbbells", "flat_bench"], primary: [.back], secondary: [.biceps], pattern: .pull,
                 cues: ["Flat back", "Pull the elbow to the hip", "Pause at the top"]),
        Exercise(id: "seated_cable_row", name: "Seated cable row", equipment: ["seated_row_machine", "cable_station"], primary: [.back], secondary: [.biceps], pattern: .pull, sports: ["archery"],
                 cues: ["Sit tall", "Squeeze the shoulder blades", "Return slowly"]),
        Exercise(id: "lat_pulldown", name: "Lat pulldown", equipment: ["lat_pulldown_machine", "cable_station"], primary: [.back], secondary: [.biceps], pattern: .pull, sports: ["swimming"],
                 cues: ["Chest up", "Pull the bar to the upper chest", "Elbows down and back"]),
        Exercise(id: "pull_up", name: "Pull-up", equipment: ["pull_up_bar"], primary: [.back, .biceps], secondary: [.core], pattern: .pull,
                 cues: ["Start from a dead hang", "Chin over the bar", "Lower all the way"], metrics: [.sets, .reps, .load], variations: ["Band-assisted pull-up", "Chin-up"]),
        Exercise(id: "trx_row", name: "Suspension row", equipment: ["suspension_trainer"], primary: [.back], secondary: [.biceps, .core], pattern: .pull,
                 cues: ["Body straight", "Pull the chest to the handles", "Walk feet forward to make it harder"], metrics: [.sets, .reps]),
        Exercise(id: "band_row", name: "Band row", equipment: ["resistance_band"], primary: [.back], secondary: [.biceps], pattern: .pull,
                 cues: ["Anchor the band at chest height", "Squeeze the shoulder blades", "Slow return"], metrics: [.sets, .reps]),
        Exercise(id: "face_pull", name: "Face pull", equipment: ["cable_station", "resistance_band"], primary: [.shoulders, .back], pattern: .pull,
                 cues: ["Rope to the forehead", "Elbows high", "Rotate the hands back"]),
        Exercise(id: "band_external_rotation", name: "Band external rotation", equipment: ["resistance_band", "cable_station"], primary: [.shoulders], pattern: .rotate, sports: ["athletics_throws", "cricket", "badminton", "volleyball", "archery", "swimming"],
                 cues: ["Elbow tucked at your side", "Rotate out slowly", "Keep the wrist straight"], metrics: [.sets, .reps]),
        Exercise(id: "bicep_curl", name: "Biceps curl", equipment: ["dumbbells", "barbell", "cable_station"], primary: [.biceps], secondary: [.forearms], pattern: .pull,
                 cues: ["Elbows by your sides", "Curl all the way up", "Lower slowly"],
                 camera: CameraSetup(view: .side, distanceMetres: 2, heightNote: "Phone at chest height", tip: "Side view so the camera sees the elbow bend.")),
        // Carry, rotate, brace
        Exercise(id: "farmer_carry", name: "Farmer's carry", equipment: ["dumbbells", "kettlebell", "trap_bar"], primary: [.forearms, .core], secondary: [.shoulders], pattern: .carry,
                 cues: ["Stand tall", "Short, quick steps", "Shoulders down"], metrics: [.sets, .load, .distance]),
        Exercise(id: "pallof_press", name: "Pallof press", equipment: ["cable_station", "resistance_band"], primary: [.core], pattern: .rotate, sports: ["athletics_throws", "kickboxing", "silambam"],
                 cues: ["Stand side-on to the anchor", "Press straight out", "Do not let the hands drift"], metrics: [.sets, .reps]),
        Exercise(id: "med_ball_rotational_throw", name: "Medicine ball rotational throw", equipment: ["medicine_ball"], primary: [.core, .shoulders], secondary: [.glutes], pattern: .rotate, sports: ["athletics_throws", "cricket"],
                 cues: ["Load the back hip", "Rotate through the hips first", "Throw with full intent"], metrics: [.sets, .reps, .load], explosive: true),
        Exercise(id: "med_ball_chest_pass", name: "Medicine ball chest pass", equipment: ["medicine_ball"], primary: [.chest, .triceps], pattern: .push, sports: ["athletics_throws"],
                 cues: ["Ball at the chest", "Step and push explosively", "Catch and reset"], metrics: [.sets, .reps, .load], explosive: true),
        Exercise(id: "plank", name: "Plank", equipment: ["none", "exercise_mat"], primary: [.core], pattern: .brace,
                 cues: ["Elbows under the shoulders", "Squeeze the glutes", "Breathe steadily"], metrics: [.sets, .time]),
        Exercise(id: "side_plank", name: "Side plank", equipment: ["none", "exercise_mat"], primary: [.core], secondary: [.shoulders], pattern: .brace,
                 cues: ["Hips lifted", "Body in a straight line", "Switch sides"], metrics: [.sets, .time]),
        Exercise(id: "hollow_hold", name: "Hollow hold", equipment: ["none", "exercise_mat"], primary: [.core], pattern: .brace,
                 cues: ["Lower back pressed down", "Arms and legs long", "Bend the knees to make it easier"], metrics: [.sets, .time]),
        Exercise(id: "dead_bug", name: "Dead bug", equipment: ["none", "exercise_mat"], primary: [.core], pattern: .brace,
                 cues: ["Back flat on the floor", "Opposite arm and leg move together", "Move slowly"], metrics: [.sets, .reps]),
        Exercise(id: "single_leg_balance", name: "Single-leg balance", equipment: ["none"], primary: [.core, .calves], pattern: .brace,
                 cues: ["Stand near support", "Soft knee", "Eyes on a fixed point"], metrics: [.sets, .time]),
        // Power and plyometrics
        Exercise(id: "power_clean", name: "Power clean", equipment: ["barbell", "lifting_platform"], primary: [.glutes, .hamstrings, .quadriceps], secondary: [.back, .shoulders], pattern: .hinge, sports: ["athletics_sprints", "athletics_throws"],
                 cues: ["Bar close to the body", "Jump and shrug", "Fast elbows into the catch"], variations: ["Hang power clean", "Clean pull"], explosive: true),
        Exercise(id: "hang_clean", name: "Hang clean", equipment: ["barbell"], primary: [.glutes, .hamstrings], secondary: [.back], pattern: .hinge, sports: ["athletics_sprints"],
                 cues: ["Start above the knee", "Extend hips violently", "Catch in a front squat"], explosive: true),
        Exercise(id: "box_jump", name: "Box jump", equipment: ["plyo_box"], primary: [.quadriceps, .glutes, .calves], pattern: .jump, sports: ["athletics_jumps", "basketball", "volleyball"],
                 cues: ["Swing the arms", "Land softly in a quarter squat", "Step down, do not jump down"], metrics: [.sets, .reps], explosive: true),
        Exercise(id: "depth_jump", name: "Depth jump", equipment: ["plyo_box"], primary: [.quadriceps, .calves], pattern: .jump, sports: ["athletics_jumps"],
                 cues: ["Step off, do not jump off", "Minimal ground contact", "Explode up"], metrics: [.sets, .reps], explosive: true),
        Exercise(id: "jump_squat", name: "Jump squat", equipment: ["none", "dumbbells"], primary: [.quadriceps, .glutes], pattern: .jump, sports: ["volleyball", "karate"],
                 cues: ["Quarter squat", "Jump as high as you can", "Land quietly"], metrics: [.sets, .reps], explosive: true),
        Exercise(id: "bounding", name: "Bounding", equipment: ["none"], primary: [.glutes, .hamstrings, .calves], pattern: .jump, sports: ["athletics_sprints", "athletics_jumps"],
                 cues: ["Drive the knee", "Stay tall", "Cover ground with each bound"], metrics: [.sets, .reps, .distance], explosive: true),
        Exercise(id: "lateral_bound", name: "Lateral bound", equipment: ["none"], primary: [.glutes, .adductors], pattern: .jump, sports: ["badminton", "basketball", "football"],
                 cues: ["Push off the outside leg", "Stick the landing", "Hold for a second"], metrics: [.sets, .reps], explosive: true),
        Exercise(id: "sled_push", name: "Sled push", equipment: ["sled"], primary: [.quadriceps, .glutes], secondary: [.calves], pattern: .gait, sports: ["athletics_sprints"],
                 cues: ["Arms locked", "Body at about 45°", "Drive the knees"], metrics: [.sets, .load, .distance], explosive: true),
        // Conditioning
        Exercise(id: "battle_rope_waves", name: "Battle rope waves", equipment: ["battle_ropes"], primary: [.shoulders, .core], secondary: [.heartAndLungs], pattern: .gait, sports: ["kickboxing"],
                 cues: ["Athletic stance", "Fast alternating waves", "Breathe"], metrics: [.sets, .time]),
        Exercise(id: "skipping", name: "Skipping", equipment: ["skipping_rope"], primary: [.calves, .heartAndLungs], pattern: .jump, sports: ["rope_skipping", "badminton", "kickboxing", "karate"],
                 cues: ["Small jumps", "Turn the rope from the wrists", "Land on the balls of the feet"], metrics: [.sets, .time, .reps]),
        Exercise(id: "burpee", name: "Burpee", equipment: ["none"], primary: [.quadriceps, .chest, .heartAndLungs], pattern: .jump,
                 cues: ["Hands down, jump back", "Chest to floor optional", "Jump up with arms overhead"], metrics: [.sets, .reps, .time]),
        Exercise(id: "calf_raise", name: "Calf raise", equipment: ["none", "dumbbells"], primary: [.calves], pattern: .push, sports: ["athletics_middle", "rope_skipping"],
                 cues: ["Full range", "Pause at the top", "Slow lowering"], metrics: [.sets, .reps]),
        Exercise(id: "treadmill_run", name: "Treadmill run", equipment: ["treadmill"], primary: [.heartAndLungs], secondary: [.quadriceps, .calves], pattern: .gait,
                 cues: ["Relaxed shoulders", "Land under your hips", "Start easy"], metrics: [.time, .distance]),
        Exercise(id: "outdoor_run", name: "Run", equipment: ["none"], primary: [.heartAndLungs], secondary: [.quadriceps, .calves], pattern: .gait,
                 cues: ["Start easy", "Conversational pace for easy runs"], metrics: [.time, .distance]),
        Exercise(id: "brisk_walk", name: "Brisk walk", equipment: ["none", "treadmill"], primary: [.heartAndLungs], pattern: .gait,
                 cues: ["Walk fast enough to raise your breathing", "Arms swing naturally"], metrics: [.time, .distance]),
        Exercise(id: "stationary_bike", name: "Bike", equipment: ["exercise_bike"], primary: [.heartAndLungs, .quadriceps], pattern: .gait,
                 cues: ["Saddle at hip height", "Smooth pedal stroke"], metrics: [.time, .distance, .power]),
        Exercise(id: "rowing_machine", name: "Row", equipment: ["rower"], primary: [.heartAndLungs, .back], secondary: [.quadriceps], pattern: .gait, sports: ["swimming"],
                 cues: ["Legs, then body, then arms", "Reverse on the way back"], metrics: [.time, .distance, .power]),
        Exercise(id: "ski_erg", name: "Ski erg", equipment: ["ski_erg_machine"], primary: [.heartAndLungs, .back], secondary: [.triceps, .core], pattern: .gait, sports: ["swimming"],
                 cues: ["Hinge with each pull", "Arms finish by the hips"], metrics: [.time, .distance, .power]),
        Exercise(id: "cross_trainer_session", name: "Cross-trainer", equipment: ["cross_trainer"], primary: [.heartAndLungs], pattern: .gait,
                 cues: ["Stand tall", "Push and pull the handles"], metrics: [.time, .distance]),
        Exercise(id: "stair_climb", name: "Stair climber", equipment: ["stair_climber"], primary: [.heartAndLungs, .glutes], pattern: .gait,
                 cues: ["Light hands on the rails", "Full steps"], metrics: [.time]),
        // Mobility and breathing
        Exercise(id: "hip_mobility_flow", name: "Hip mobility flow", equipment: ["none", "exercise_mat"], primary: [.hipFlexors, .glutes], pattern: .mobility,
                 cues: ["Move slowly", "Breathe into each position", "Stay in a comfortable range"], metrics: [.time]),
        Exercise(id: "thoracic_rotation", name: "Thoracic rotation", equipment: ["none", "exercise_mat"], primary: [.back], pattern: .mobility,
                 cues: ["Knees stacked", "Rotate from the upper back", "Follow the hand with your eyes"], metrics: [.sets, .reps]),
        Exercise(id: "box_breathing", name: "Box breathing", equipment: ["none"], primary: [], pattern: .breathing, sports: ["archery", "chess", "yoga"],
                 cues: ["In for four", "Hold for four", "Out for four", "Hold for four"], metrics: [.time])
    ]
}
