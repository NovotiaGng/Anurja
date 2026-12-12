import CloudKit
import Foundation
import Observation

// Screens talk only to these protocols, never to concrete backend types.
// The implementations at the bottom of this file are the stand-ins used
// until Phases 5 and 6: in-memory stores that really work but do not
// persist, and "unavailable" services that report no data and never invent
// values.

@MainActor
public protocol WorkoutRepository: AnyObject {
    func workouts() -> [Workout]
    /// Inserts or replaces by `id`, so saving the same workout twice never
    /// creates a duplicate (spec 10.4).
    func save(_ workout: Workout)
    func delete(id: UUID)
    func deleteAllWorkouts()
}

@MainActor
public protocol ProfileStore: AnyObject {
    func load() -> UserProfile?
    func save(_ profile: UserProfile)
    func clear()
}

@MainActor
public protocol NutritionRepository: AnyObject {
    func meals() -> [MealEntry]
    func save(_ meal: MealEntry)
    func deleteMeal(id: UUID)
    func water() -> [WaterEntry]
    func add(_ water: WaterEntry)
    func savedMeals() -> [MealEntry]
    func saveAsFavourite(_ meal: MealEntry)
    func deleteAllNutrition()
}

public protocol HealthDataProvider: Sendable {
    var isAvailable: Bool { get }
    func requestAuthorization() async -> Bool
    func samples(_ kind: VitalKind, from start: Date, to end: Date) async -> [VitalSample]
    func lastNightSleep() async -> SleepSummary?
    func activity(on day: Date) async -> ActivitySummary?
    /// Writes a finished workout to Apple Health. Returns false if it was
    /// not written. Saving the same workout again is a no-op.
    func save(_ workout: Workout) async -> Bool
    func save(_ meal: MealEntry) async -> Bool
    func save(_ water: WaterEntry) async -> Bool
    /// Calls `handler` when new samples arrive, including in the background.
    func observeChanges(_ handler: @escaping @Sendable () -> Void)
    /// Birth year, sex, height and weight from Health, to fill in the
    /// profile. Nil when Health has none of them or access was refused.
    func bodyDetails() async -> BodyDetails?
}

extension HealthDataProvider {
    public func bodyDetails() async -> BodyDetails? { nil }
}

/// What Health knows about the person's body. Any part can be missing.
public struct BodyDetails: Hashable, Sendable {
    public var birthYear: Int?
    public var sex: Sex?
    public var heightCm: Double?
    public var weightKg: Double?

    public init(birthYear: Int? = nil, sex: Sex? = nil, heightCm: Double? = nil, weightKg: Double? = nil) {
        self.birthYear = birthYear
        self.sex = sex
        self.heightCm = heightCm
        self.weightKg = weightKg
    }

    public var isEmpty: Bool { birthYear == nil && sex == nil && heightCm == nil && weightKg == nil }

    /// Copies what Health knows into the profile, keeping anything Health lacks.
    public func apply(to profile: inout UserProfile) {
        if let birthYear { profile.birthYear = birthYear }
        if let sex { profile.sex = sex }
        if let heightCm { profile.heightCm = heightCm.rounded() }
        if let weightKg { profile.weightKg = (weightKg * 10).rounded() / 10 }
    }
}

@MainActor
public protocol ReadinessProvider: AnyObject {
    func readiness(on date: Date) async -> ReadinessSnapshot?
    /// "Worth a look" flags against the person's own baseline (spec 11.6).
    func alerts(on date: Date) async -> [BaselineAlert]
}

/// The kinds of record the local store holds; sync uses the same names.
public enum StoreKind: String, CaseIterable, Sendable {
    case workout, meal, favourite, water, profile
}

/// What sync needs from the local store: raw records by kind and key, so
/// changes from iCloud are applied without knowing each domain type.
@MainActor
public protocol SyncableStore: AnyObject {
    func record(kind: StoreKind, key: String) -> (date: Date, payload: Data)?
    func keys() -> [(kind: StoreKind, key: String)]
    func applyRemote(kind: StoreKind, key: String, date: Date, payload: Data)
    func deleteRemote(kind: StoreKind, key: String)
}

/// The person's own data in their private iCloud database, and summaries
/// shared with coaches (spec 10.4, 13). Nothing syncs until the person
/// signs in with Apple and turns syncing on.
@MainActor
public protocol SyncService: AnyObject {
    var state: SyncState { get }
    var shares: [CoachShare] { get }
    /// The Sign in with Apple user, if signed in.
    var accountName: String? { get }
    var isSyncEnabled: Bool { get }
    /// Called after changes from another device were applied to the store.
    var onRemoteChange: (() -> Void)? { get set }
    func signedIn(userID: String, name: String?)
    func signOut()
    func setSyncEnabled(_ enabled: Bool) async
    func enqueueSave(kind: StoreKind, key: String)
    func enqueueDeletion(kind: StoreKind, key: String)
    /// Publishes the athlete's summary to every coach, filtered per coach.
    func publish(_ summary: AthleteSummary) async
    /// The container an invitation is shared from; nil until signed in.
    var shareContainer: CKContainer? { get }
    /// Creates a coach's zone and its share. Nothing is shared with the
    /// coach until the athlete turns on data types for them.
    func prepareShare(name: String, role: CoachRole) async throws -> CKShare
    func update(_ share: CoachShare)
    func revoke(shareID: String, deleteSharedData: Bool) async
    /// Deletes everything Anurja holds in iCloud and stops all sharing.
    func deleteAllCloudData() async
}

@MainActor
public protocol SquadService: AnyObject {
    func athletes() async -> [AthleteSummary]
    /// The coach accepts an athlete's invitation.
    func accept(_ metadata: CKShare.Metadata) async -> Bool
}

@MainActor
public protocol ExerciseDetectionService: AnyObject {
    var availability: DetectionAvailability { get }
    /// Auto mode can name the exercise (a trained model is present).
    var canDetectExercise: Bool { get }
    var state: DetectionState { get }
    /// True whenever the camera is running; the screen shows an indicator.
    var isCameraInUse: Bool { get }
    var landmarks: [PoseLandmark] { get }
    var liveReps: Int { get }
    var detectedExerciseID: String? { get }
    var confidence: Double? { get }
    func start(mode: DetectionMode, exerciseID: String?)
    /// Ends the current set and returns the result for confirmation.
    func finishSet() -> DetectedSet?
    func stop()
}

@MainActor
public protocol HomeEnvironmentService: AnyObject {
    var isAvailable: Bool { get }
    /// Asks for Home access. Nothing reads the Home app before this.
    func requestAccess() async -> Bool
    func places() async -> [HomePlace]
    func run(sceneID: String, placeID: String) async throws
}

@MainActor
public protocol EquipmentTagService: AnyObject {
    var canScanQR: Bool { get }
    var canReadNFC: Bool { get }
    var canWriteNFC: Bool { get }
    func readNFCTag() async throws -> String
    func writeNFCTag(_ payload: String) async throws
}

@MainActor
public protocol DeviceConnectionService: AnyObject {
    var sources: [DataSource] { get }
    /// Live readings from a connected Bluetooth heart rate sensor.
    var onHeartRate: ((HeartRatePoint) -> Void)? { get set }
    func isAvailable(_ route: DataRoute) -> Bool
    func connect(_ route: DataRoute) async -> Bool
    func disconnect(sourceID: String, deleteImported: Bool) async
    func update(_ source: DataSource)
}

@MainActor
public protocol NotificationScheduling: AnyObject {
    func requestAuthorization() async -> Bool
    /// A reminder inside quiet hours is moved to when they end.
    func scheduleDailyReminder(id: String, title: String, body: String, hour: Int, minute: Int) async
    /// Delivered now, or when quiet hours end. The same `id` replaces any
    /// alert still waiting, so it is never sent twice.
    func alert(id: String, title: String, body: String) async
    func cancel(id: String)
    func cancelAll()
}

@MainActor
public protocol WorkoutLiveActivity: AnyObject {
    func start(title: String, detail: String, startDate: Date)
    func update(detail: String)
    func end()
}

@MainActor
public protocol CompanionLink: AnyObject {
    var onLoggedSet: ((LoggedSet) -> Void)? { get set }
    /// Heart rate and energy from the watch's live workout session.
    var onVitals: ((SessionVitals) -> Void)? { get set }
    /// Watch motion during a detection set, already on the phone's clock.
    var onMotion: (([MotionSample]) -> Void)? { get set }
    /// The watch app is open and can stream right now.
    var isWatchReachable: Bool { get }
    func activate()
    func send(_ snapshot: GlanceSnapshot, todaySession: ProgramSession?)
    func startMotionStream()
    func stopMotionStream()
}

/// The watch side of the phone link: receives the glance and today's session,
/// sends back sets logged on the watch.
@MainActor
public protocol WatchCompanionLink: AnyObject {
    var onGlance: ((GlanceSnapshot, ProgramSession?) -> Void)? { get set }
    /// The phone asks the watch to start (true) or stop streaming motion.
    var onMotionStreamRequest: ((Bool) -> Void)? { get set }
    func activate()
    func send(_ set: LoggedSet)
    func send(_ vitals: SessionVitals)
    /// Motion samples with watch-clock times; the phone corrects them.
    func send(_ motion: [MotionSample])
}

public protocol GlanceStore: Sendable {
    func load() -> GlanceSnapshot?
    func save(_ snapshot: GlanceSnapshot)
}

/// What an equipment QR code or NFC tag holds (spec 8.1).
public enum EquipmentTag {
    public static let prefix = "anurja://equipment/"

    public static func payload(for equipmentID: String, gymID: String? = nil) -> String {
        prefix + equipmentID + (gymID.map { "?gym=\($0)" } ?? "")
    }

    public static func equipmentID(from payload: String) -> String? {
        let trimmed = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix(prefix) else {
            return EquipmentLibrary.equipment(id: trimmed)?.id
        }
        let rest = trimmed.dropFirst(prefix.count)
        let id = String(rest.split(separator: "?", maxSplits: 1).first ?? "")
        return EquipmentLibrary.equipment(id: id)?.id
    }
}
