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

// MARK: - Stand-ins

@MainActor
public final class InMemoryWorkoutRepository: WorkoutRepository {
    private var store: [UUID: Workout] = [:]

    public init(_ workouts: [Workout] = []) {
        for workout in workouts { store[workout.id] = workout }
    }

    public func workouts() -> [Workout] { store.values.sorted { $0.start > $1.start } }
    public func save(_ workout: Workout) { store[workout.id] = workout }
    public func delete(id: UUID) { store[id] = nil }
    public func deleteAllWorkouts() { store.removeAll() }
}

@MainActor
public final class InMemoryProfileStore: ProfileStore {
    private var profile: UserProfile?

    public init(_ profile: UserProfile? = nil) { self.profile = profile }

    public func load() -> UserProfile? { profile }
    public func save(_ profile: UserProfile) { self.profile = profile }
    public func clear() { profile = nil }
}

@MainActor
public final class InMemoryNutritionRepository: NutritionRepository {
    private var mealStore: [MealEntry]
    private var waterStore: [WaterEntry]
    private var favourites: [MealEntry] = []

    public init(meals: [MealEntry] = [], water: [WaterEntry] = []) {
        mealStore = meals
        waterStore = water
    }

    public func meals() -> [MealEntry] { mealStore.sorted { $0.date > $1.date } }

    public func save(_ meal: MealEntry) {
        mealStore.removeAll { $0.id == meal.id }
        mealStore.append(meal)
    }

    public func deleteMeal(id: UUID) { mealStore.removeAll { $0.id == id } }
    public func water() -> [WaterEntry] { waterStore }
    public func add(_ water: WaterEntry) { waterStore.append(water) }
    public func savedMeals() -> [MealEntry] { favourites }

    public func saveAsFavourite(_ meal: MealEntry) {
        guard !favourites.contains(where: { $0.name == meal.name && $0.servings == meal.servings }) else { return }
        favourites.append(meal)
    }

    public func deleteAllNutrition() {
        mealStore.removeAll()
        waterStore.removeAll()
        favourites.removeAll()
    }
}

public struct UnavailableHealthData: HealthDataProvider {
    public init() {}

    public var isAvailable: Bool { false }
    public func requestAuthorization() async -> Bool { false }
    public func samples(_ kind: VitalKind, from start: Date, to end: Date) async -> [VitalSample] { [] }
    public func lastNightSleep() async -> SleepSummary? { nil }
    public func activity(on day: Date) async -> ActivitySummary? { nil }
    public func save(_ workout: Workout) async -> Bool { false }
    public func save(_ meal: MealEntry) async -> Bool { false }
    public func save(_ water: WaterEntry) async -> Bool { false }
    public func observeChanges(_ handler: @escaping @Sendable () -> Void) {}
}

@MainActor
public final class UnavailableReadiness: ReadinessProvider {
    public init() {}
    public func readiness(on date: Date) async -> ReadinessSnapshot? { nil }
    public func alerts(on date: Date) async -> [BaselineAlert] { [] }
}

@MainActor
public final class LocalOnlySync: SyncService {
    public struct NotAvailable: Error {}

    public init() {}

    public var state: SyncState { .notSignedIn }
    public var shares: [CoachShare] { [] }
    public var accountName: String? { nil }
    public var isSyncEnabled: Bool { false }
    public var onRemoteChange: (() -> Void)?
    public func signedIn(userID: String, name: String?) {}
    public func signOut() {}
    public func setSyncEnabled(_ enabled: Bool) async {}
    public func enqueueSave(kind: StoreKind, key: String) {}
    public func enqueueDeletion(kind: StoreKind, key: String) {}
    public func publish(_ summary: AthleteSummary) async {}
    public var shareContainer: CKContainer? { nil }
    public func prepareShare(name: String, role: CoachRole) async throws -> CKShare { throw NotAvailable() }
    public func update(_ share: CoachShare) {}
    public func revoke(shareID: String, deleteSharedData: Bool) async {}
    public func deleteAllCloudData() async {}
}

@MainActor
public final class EmptySquad: SquadService {
    public init() {}
    public func athletes() async -> [AthleteSummary] { [] }
    public func accept(_ metadata: CKShare.Metadata) async -> Bool { false }
}

@MainActor
@Observable
public final class UnavailableExerciseDetection: ExerciseDetectionService {
    public init() {}

    public var availability: DetectionAvailability { .unavailable }
    public var canDetectExercise: Bool { false }
    public var state: DetectionState { .idle }
    public var isCameraInUse: Bool { false }
    public var landmarks: [PoseLandmark] { [] }
    public var liveReps: Int { 0 }
    public var detectedExerciseID: String? { nil }
    public var confidence: Double? { nil }
    public func start(mode: DetectionMode, exerciseID: String?) {}
    public func finishSet() -> DetectedSet? { nil }
    public func stop() {}
}

@MainActor
public final class UnavailableHome: HomeEnvironmentService {
    public struct NotAvailable: Error {}

    public init() {}

    public var isAvailable: Bool { false }
    public func requestAccess() async -> Bool { false }
    public func places() async -> [HomePlace] { [] }
    public func run(sceneID: String, placeID: String) async throws { throw NotAvailable() }
}

@MainActor
public final class UnavailableTags: EquipmentTagService {
    public struct NotAvailable: Error {}

    public init() {}

    public var canScanQR: Bool { false }
    public var canReadNFC: Bool { false }
    public var canWriteNFC: Bool { false }
    public func readNFCTag() async throws -> String { throw NotAvailable() }
    public func writeNFCTag(_ payload: String) async throws { throw NotAvailable() }
}

@MainActor
public final class NoDeviceConnections: DeviceConnectionService {
    public init() {}

    public var sources: [DataSource] { [] }
    public var onHeartRate: ((HeartRatePoint) -> Void)?
    public func isAvailable(_ route: DataRoute) -> Bool { false }
    public func connect(_ route: DataRoute) async -> Bool { false }
    public func disconnect(sourceID: String, deleteImported: Bool) async {}
    public func update(_ source: DataSource) {}
}

@MainActor
public final class UnavailableNotifications: NotificationScheduling {
    public init() {}

    public func requestAuthorization() async -> Bool { false }
    public func scheduleDailyReminder(id: String, title: String, body: String, hour: Int, minute: Int) async {}
    public func alert(id: String, title: String, body: String) async {}
    public func cancel(id: String) {}
    public func cancelAll() {}
}

@MainActor
public final class NoLiveActivity: WorkoutLiveActivity {
    public init() {}

    public func start(title: String, detail: String, startDate: Date) {}
    public func update(detail: String) {}
    public func end() {}
}

@MainActor
public final class UnconnectedCompanionLink: CompanionLink {
    public init() {}

    public var onLoggedSet: ((LoggedSet) -> Void)?
    public var onVitals: ((SessionVitals) -> Void)?
    public var onMotion: (([MotionSample]) -> Void)?
    public var isWatchReachable: Bool { false }
    public func activate() {}
    public func send(_ snapshot: GlanceSnapshot, todaySession: ProgramSession?) {}
    public func startMotionStream() {}
    public func stopMotionStream() {}
}

@MainActor
public final class UnconnectedWatchLink: WatchCompanionLink {
    public init() {}

    public var onGlance: ((GlanceSnapshot, ProgramSession?) -> Void)?
    public var onMotionStreamRequest: ((Bool) -> Void)?
    public func activate() {}
    public func send(_ set: LoggedSet) {}
    public func send(_ vitals: SessionVitals) {}
    public func send(_ motion: [MotionSample]) {}
}

/// Shares the glance snapshot with widgets through the App Group.
public struct AppGroupGlanceStore: GlanceStore {
    public static let appGroup = "group.com.novotia.anurja"
    private static let key = "glance.v1"

    public init() {}

    public func load() -> GlanceSnapshot? {
        guard let data = UserDefaults(suiteName: Self.appGroup)?.data(forKey: Self.key) else { return nil }
        return try? JSONDecoder().decode(GlanceSnapshot.self, from: data)
    }

    public func save(_ snapshot: GlanceSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        UserDefaults(suiteName: Self.appGroup)?.set(data, forKey: Self.key)
    }
}
