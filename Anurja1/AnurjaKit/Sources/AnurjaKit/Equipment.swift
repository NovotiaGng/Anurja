import Foundation

public enum EquipmentCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case freeWeights, racksAndBenches, cableStations, selectorisedMachines, plateLoadedMachines, cardioMachines,
        functionalGear, bodyweight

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

    public init(
        id: String, name: String, category: EquipmentCategory, symbol: String,
        connectivity: EquipmentConnectivity = .none
    ) {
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
    case chest, back, shoulders, biceps, triceps, forearms, core, glutes, quadriceps, hamstrings, calves, hipFlexors,
        adductors, heartAndLungs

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

    public init(
        id: String, name: String, equipment: [String], primary: [Muscle], secondary: [Muscle] = [],
        pattern: MovementPattern, sports: [String] = [], cues: [String],
        metrics: [ExerciseMetric] = [.sets, .reps, .load], variations: [String] = [], camera: CameraSetup? = nil,
        explosive: Bool = false
    ) {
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
        Equipment(
            id: "adjustable_bench", name: "Adjustable bench", category: .racksAndBenches,
            symbol: "rectangle.portrait.on.rectangle.portrait"),
        Equipment(
            id: "lifting_platform", name: "Lifting platform", category: .racksAndBenches, symbol: "square.dashed"),
        Equipment(id: "pull_up_bar", name: "Pull-up bar", category: .racksAndBenches, symbol: "figure.climbing"),
        Equipment(id: "cable_station", name: "Cable station", category: .cableStations, symbol: "cable.connector"),
        Equipment(
            id: "lat_pulldown_machine", name: "Lat pulldown", category: .selectorisedMachines,
            symbol: "arrow.down.to.line"),
        Equipment(
            id: "seated_row_machine", name: "Seated row", category: .selectorisedMachines,
            symbol: "arrow.left.to.line"),
        Equipment(
            id: "chest_press_machine", name: "Chest press", category: .selectorisedMachines,
            symbol: "arrow.right.to.line"),
        Equipment(
            id: "shoulder_press_machine", name: "Shoulder press", category: .selectorisedMachines,
            symbol: "arrow.up.to.line"),
        Equipment(
            id: "leg_curl_machine", name: "Leg curl", category: .selectorisedMachines, symbol: "arrow.uturn.down"),
        Equipment(
            id: "leg_extension_machine", name: "Leg extension", category: .selectorisedMachines,
            symbol: "arrow.uturn.up"),
        Equipment(id: "leg_press", name: "Leg press", category: .plateLoadedMachines, symbol: "arrow.up.forward"),
        Equipment(id: "hack_squat", name: "Hack squat", category: .plateLoadedMachines, symbol: "arrow.up.and.down"),
        Equipment(
            id: "treadmill", name: "Treadmill", category: .cardioMachines, symbol: "figure.run.treadmill",
            connectivity: .gymKitOrFTMS),
        Equipment(
            id: "exercise_bike", name: "Exercise bike", category: .cardioMachines, symbol: "figure.indoor.cycle",
            connectivity: .gymKitOrFTMS),
        Equipment(
            id: "rower", name: "Rower", category: .cardioMachines, symbol: "figure.rower", connectivity: .gymKitOrFTMS),
        Equipment(
            id: "ski_erg_machine", name: "Ski erg", category: .cardioMachines, symbol: "figure.skiing.crosscountry",
            connectivity: .gymKitOrFTMS),
        Equipment(
            id: "cross_trainer", name: "Cross-trainer", category: .cardioMachines, symbol: "figure.elliptical",
            connectivity: .gymKitOrFTMS),
        Equipment(
            id: "stair_climber", name: "Stair climber", category: .cardioMachines, symbol: "figure.stair.stepper",
            connectivity: .gymKitOrFTMS),
        Equipment(id: "battle_ropes", name: "Battle ropes", category: .functionalGear, symbol: "water.waves"),
        Equipment(id: "sled", name: "Sled", category: .functionalGear, symbol: "arrow.forward.square"),
        Equipment(id: "plyo_box", name: "Plyo box", category: .functionalGear, symbol: "cube"),
        Equipment(
            id: "resistance_band", name: "Resistance band", category: .functionalGear,
            symbol: "point.topleft.down.to.point.bottomright.curvepath"),
        Equipment(id: "medicine_ball", name: "Medicine ball", category: .functionalGear, symbol: "circle.fill"),
        Equipment(
            id: "suspension_trainer", name: "Suspension trainer (TRX)", category: .functionalGear,
            symbol: "line.diagonal"),
        Equipment(id: "skipping_rope", name: "Skipping rope", category: .functionalGear, symbol: "figure.jumprope"),
        Equipment(id: "exercise_mat", name: "Exercise mat", category: .functionalGear, symbol: "rectangle.fill"),
        Equipment(
            id: "velocity_sensor", name: "Bar-speed sensor", category: .functionalGear, symbol: "speedometer",
            connectivity: .bluetoothSensor),
        Equipment(id: "none", name: "Bodyweight only", category: .bodyweight, symbol: "figure.stand")
    ]
}
