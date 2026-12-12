import AnurjaKit
import CloudKit
import Foundation
import Observation

/// Every backend the screens use, held only as protocols (Phase 3 boundaries).
@MainActor
struct Services {
    var workouts: any WorkoutRepository
    var profiles: any ProfileStore
    var nutrition: any NutritionRepository
    var health: any HealthDataProvider
    var readiness: any ReadinessProvider
    var sync: any SyncService
    var squad: any SquadService
    var detection: any ExerciseDetectionService
    var home: any HomeEnvironmentService
    var tags: any EquipmentTagService
    var devices: any DeviceConnectionService
    var notifications: any NotificationScheduling
    var liveActivity: any WorkoutLiveActivity
    var companion: any CompanionLink
    var glance: any GlanceStore
    /// True when the on-device store could not be opened: data then lives
    /// only until the app closes, and the app says so.
    var storageUnavailable = false

    /// What ships until Phase 5: in-memory stores and services that report
    /// "not available" rather than inventing data.
    static func standIns() -> Services {
        Services(
            workouts: InMemoryWorkoutRepository(), profiles: InMemoryProfileStore(),
            nutrition: InMemoryNutritionRepository(),
            health: UnavailableHealthData(), readiness: UnavailableReadiness(), sync: LocalOnlySync(),
            squad: EmptySquad(),
            detection: UnavailableExerciseDetection(), home: UnavailableHome(), tags: UnavailableTags(),
            devices: NoDeviceConnections(),
            notifications: UnavailableNotifications(), liveActivity: ActivityKitWorkoutActivity(),
            companion: UnconnectedCompanionLink(),
            glance: AppGroupGlanceStore())
    }
}

extension Services {
    /// The real services. UI tests pass `-AnurjaInMemoryStore` (debug
    /// builds only) so every run starts from a fresh install.
    static func live() -> Services {
        var inMemory = false
        #if DEBUG
        inMemory = ProcessInfo.processInfo.arguments.contains("-AnurjaInMemoryStore")
        #endif
        var services = standIns()
        if let store = try? SwiftDataStore(inMemory: inMemory) {
            services.workouts = store
            services.profiles = store
            services.nutrition = store
            if !inMemory {
                services.sync = CloudKitSync(store: store)
                services.squad = CloudKitSquad()
            }
        } else {
            services.storageUnavailable = true
        }
        let health = HealthKitProvider()
        services.health = health
        services.home = HomeKitEnvironment()
        services.tags = EquipmentTags()
        services.devices = DeviceConnections(health: health)
        let profiles = services.profiles
        services.notifications = LocalNotifications { profiles.load()?.quietHours ?? QuietHours() }
        services.readiness = EngineReadinessProvider(
            health: health, workouts: services.workouts, nutrition: services.nutrition, profiles: profiles,
            home: services.home
        ) { (AppSettings.sleepRoomID, AppSettings.heatLimits) }
        services.companion = PhoneWatchLink()
        services.detection = CameraDetection(
            estimator: makePoseEstimator(), classifier: CoreMLExerciseClassifier(), companion: services.companion)
        return services
    }
}
