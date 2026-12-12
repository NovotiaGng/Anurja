import CloudKit
import Foundation
import Observation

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
