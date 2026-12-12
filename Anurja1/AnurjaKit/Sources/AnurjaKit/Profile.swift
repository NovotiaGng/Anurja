import Foundation

public enum AppMode: String, Codable, CaseIterable, Sendable {
    case everyday, athlete
}

public enum FitnessGoal: String, Codable, CaseIterable, Identifiable, Sendable {
    case getFitter, loseFat, buildMuscle, getStronger, improveStamina, moveBetter, stayHealthy

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .getFitter: "figure.walk.motion"
        case .loseFat: "flame"
        case .buildMuscle: "figure.strengthtraining.functional"
        case .getStronger: "dumbbell"
        case .improveStamina: "heart"
        case .moveBetter: "figure.flexibility"
        case .stayHealthy: "leaf"
        }
    }
}

public enum Experience: String, Codable, CaseIterable, Identifiable, Sendable {
    case new, returning, regular

    public var id: String { rawValue }
}

public enum TrainingLocation: String, Codable, CaseIterable, Identifiable, Sendable {
    case fullGym, home, minimalEquipment

    public var id: String { rawValue }
}

public enum Sex: String, Codable, CaseIterable, Identifiable, Sendable {
    case female, male, notSaid

    public var id: String { rawValue }
}

public enum HealthCondition: String, Codable, CaseIterable, Identifiable, Sendable {
    case highBloodPressure, diabetes, heartCondition, pregnancy

    public var id: String { rawValue }
}

/// Short pre-exercise health questions (spec 7.1), written in Anurja's own
/// words. Any "yes" means the app advises speaking to a doctor first and
/// uses gentler progressions. Legal review confirms the final wording.
public enum ReadinessQuestion: String, Codable, CaseIterable, Identifiable, Sendable {
    case heartOrBloodPressure, chestPain, dizziness, boneOrJoint, medication, supervisedOnly

    public var id: String { rawValue }
}

public struct ParentalConsent: Codable, Hashable, Sendable {
    public var guardianName: String
    public var date: Date

    public init(guardianName: String, date: Date) {
        self.guardianName = guardianName
        self.date = date
    }
}

public struct QuietHours: Codable, Hashable, Sendable {
    public var startHour: Int
    public var endHour: Int

    public init(startHour: Int = 22, endHour: Int = 7) {
        self.startHour = startHour
        self.endHour = endHour
    }

    public func contains(hour: Int) -> Bool {
        startHour <= endHour ? (startHour..<endHour).contains(hour) : (hour >= startHour || hour < endHour)
    }

    /// `date` itself when it falls outside quiet hours, otherwise the moment
    /// quiet hours end, so an alert waits instead of being lost.
    public func nextAllowed(after date: Date, calendar: Calendar = .current) -> Date {
        guard contains(hour: calendar.component(.hour, from: date)),
            let end = calendar.nextDate(
                after: date, matching: DateComponents(hour: endHour, minute: 0), matchingPolicy: .nextTime)
        else { return date }
        return end
    }
}

/// "Worth a look" wording for baseline alerts (spec 11.6): supportive,
/// never a diagnosis. Kept with the rule that raises them.
extension BaselineAlert {
    /// Stable per day, so the same alert is sent at most once a day.
    public func identifier(on date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let name =
            switch self {
            case .restingHeartRateHigh: "rhr"
            case .hrvLow: "hrv"
            case .loadSpike: "load"
            }
        return "alert.\(name).\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }
}

public struct UserProfile: Codable, Hashable, Sendable {
    public var name: String
    public var birthYear: Int?
    public var sex: Sex
    public var heightCm: Double?
    public var weightKg: Double?
    public var mode: AppMode
    public var goal: FitnessGoal
    public var experience: Experience
    public var daysPerWeek: Int
    public var minutesPerSession: Int
    public var location: TrainingLocation
    public var conditions: Set<HealthCondition>
    public var injuries: String
    public var questionnaireYes: Set<ReadinessQuestion>
    public var primarySportID: String?
    public var secondarySportIDs: [String]
    public var programID: String?
    public var parentalConsent: ParentalConsent?
    public var quietHours: QuietHours
    /// Doctor-set ranges, for people who monitor a condition (spec 7.2).
    public var doctorRanges: [VitalKind: ClosedRange<Double>]
    /// Saving detection clips for coach review is off by default and needs
    /// consent, and parental consent for minors (spec 8.6).
    public var savesDetectionClips: Bool

    public init(
        name: String = "", birthYear: Int? = nil, sex: Sex = .notSaid, heightCm: Double? = nil, weightKg: Double? = nil,
        mode: AppMode = .everyday, goal: FitnessGoal = .stayHealthy, experience: Experience = .new,
        daysPerWeek: Int = 3, minutesPerSession: Int = 45, location: TrainingLocation = .fullGym,
        conditions: Set<HealthCondition> = [], injuries: String = "", questionnaireYes: Set<ReadinessQuestion> = [],
        primarySportID: String? = nil, secondarySportIDs: [String] = [], programID: String? = nil,
        parentalConsent: ParentalConsent? = nil, quietHours: QuietHours = QuietHours(),
        doctorRanges: [VitalKind: ClosedRange<Double>] = [:], savesDetectionClips: Bool = false
    ) {
        self.name = name
        self.birthYear = birthYear
        self.sex = sex
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.mode = mode
        self.goal = goal
        self.experience = experience
        self.daysPerWeek = daysPerWeek
        self.minutesPerSession = minutesPerSession
        self.location = location
        self.conditions = conditions
        self.injuries = injuries
        self.questionnaireYes = questionnaireYes
        self.primarySportID = primarySportID
        self.secondarySportIDs = secondarySportIDs
        self.programID = programID
        self.parentalConsent = parentalConsent
        self.quietHours = quietHours
        self.doctorRanges = doctorRanges
        self.savesDetectionClips = savesDetectionClips
    }

    public func age(on date: Date = Date(), calendar: Calendar = .current) -> Int? {
        birthYear.map { calendar.component(.year, from: date) - $0 }
    }

    public var isMinor: Bool { (age() ?? 18) < 18 }

    /// Answers that call for a doctor's advice and gentler progressions.
    public var needsCaution: Bool {
        !questionnaireYes.isEmpty || !conditions.isEmpty || (age() ?? 0) >= 65
    }

    public var primarySport: SportProfile? { primarySportID.flatMap(SportLibrary.sport(id:)) }

    public var program: ProgramTemplate? { programID.flatMap(ProgramLibrary.program(id:)) }

    public var allSports: [SportProfile] {
        ([primarySportID].compactMap { $0 } + secondarySportIDs).compactMap(SportLibrary.sport(id:))
    }
}

public enum StarterPlan {
    /// Picks a starter program from the library from the onboarding answers
    /// (spec 7.1). Caution answers always get the gentle program.
    public static func program(for profile: UserProfile) -> ProgramTemplate {
        ProgramLibrary.program(id: programID(for: profile)) ?? ProgramLibrary.all[0]
    }

    static func programID(for profile: UserProfile) -> String {
        if profile.needsCaution { return "gentle_start" }
        if profile.mode == .athlete, let sport = profile.primarySport, let id = sportProgram(sport, profile) {
            return id
        }
        return profile.location == .fullGym ? gymProgram(profile) : homeProgram(profile.goal)
    }

    /// Sports whose demands call for a particular block; nil for the rest.
    static func sportProgram(_ sport: SportProfile, _ profile: UserProfile) -> String? {
        let experienced = profile.experience == .regular
        switch sport.id {
        case "athletics_sprints", "athletics_jumps", "athletics_throws", "volleyball", "basketball":
            return experienced ? "power_speed_block" : "beginner_full_body"
        case "powerlifting":
            return experienced ? "powerlifting_12_week" : "beginner_full_body"
        case "athletics_middle", "cycling", "swimming", "rope_skipping":
            return "aerobic_base"
        case "yoga", "chess", "archery", "equestrian":
            return "move_better"
        default:
            return nil
        }
    }

    static func homeProgram(_ goal: FitnessGoal) -> String {
        switch goal {
        case .improveStamina: "aerobic_base"
        case .moveBetter: "move_better"
        default: "home_minimal"
        }
    }

    static func gymProgram(_ profile: UserProfile) -> String {
        let experienced = profile.experience == .regular
        switch profile.goal {
        case .loseFat: return "fat_loss_mix"
        case .improveStamina: return "aerobic_base"
        case .moveBetter: return "move_better"
        case .buildMuscle:
            guard experienced else { return "beginner_full_body" }
            return profile.daysPerWeek >= 6 ? "push_pull_legs" : "upper_lower"
        case .getStronger:
            return experienced && profile.daysPerWeek >= 4 ? "upper_lower" : "beginner_full_body"
        case .getFitter, .stayHealthy:
            return "beginner_full_body"
        }
    }
}
