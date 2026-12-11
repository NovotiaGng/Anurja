import CoreGraphics
import Foundation
import Observation

// Boundaries between the UI and the services behind it. Screens and AppState
// only see these protocols. The "Unavailable…"/"InMemory…" types below are
// temporary stand-ins from Phase 3: they return no data rather than made-up
// data, and Phase 5/6 replace each one with the real service.

// MARK: - Health data

enum CumulativeMetric: Sendable {
    case steps
    case distanceMeters
    case activeEnergyKilocalories
}

protocol HealthDataProvider: Sendable {
    /// Asks for read access. Returns false when health data can't be read.
    func requestAuthorization() async -> Bool
    func glucose(since start: Date) async -> [GlucosePoint]
    func total(_ metric: CumulativeMetric, since start: Date) async -> Double
    func latestHeartRate(since start: Date) async -> Int?
    /// Hours asleep in the last night, nil when nothing was recorded.
    func lastNightSleepHours() async -> Double?
}

/// Temporary until Phase 5 (HealthKit). Reports that no health data is available.
struct UnavailableHealthDataProvider: HealthDataProvider {
    func requestAuthorization() async -> Bool { false }
    func glucose(since start: Date) async -> [GlucosePoint] { [] }
    func total(_ metric: CumulativeMetric, since start: Date) async -> Double { 0 }
    func latestHeartRate(since start: Date) async -> Int? { nil }
    func lastNightSleepHours() async -> Double? { nil }
}

// MARK: - Logged records and settings

/// Everything the person has set up and logged.
struct PersistedState: Codable {
    var didFinishOnboarding: Bool
    var tab: AppTab
    var watchConnected: Bool
    var cgmConnected: Bool
    var meals: [MealLog]
    var checkIns: [HabitCheckIn]
    var sessions: [CoachSession]
    var plan: HabitPlan
    var handledWatchIDs: [String]
    var profile: UserProfile
    var insulinLogs: [InsulinLog]
    var reminder: ReminderSlot
    var gmiHistory: [String: Double]
}

@MainActor
protocol LogRepository: AnyObject {
    func load() -> PersistedState?
    func save(_ state: PersistedState)
    func clear()
}

/// Temporary until Phase 5 (SwiftData). Keeps everything in memory only, so
/// nothing survives an app relaunch.
@MainActor
final class InMemoryLogRepository: LogRepository {
    private var stored: PersistedState?

    func load() -> PersistedState? { stored }
    func save(_ state: PersistedState) { stored = state }
    func clear() { stored = nil }
}

// MARK: - Notifications

@MainActor
protocol NotificationScheduling: AnyObject {
    func requestAuthorization() async -> Bool
    func scheduleReminder(_ slot: ReminderSlot, title: String)
    func clearAll()
}

/// Temporary until Phase 5 (UserNotifications). Remembers the requested
/// reminder and delivers nothing.
@MainActor
final class InMemoryNotificationScheduler: NotificationScheduling {
    private(set) var reminder: (slot: ReminderSlot, title: String)?

    func requestAuthorization() async -> Bool { false }

    func scheduleReminder(_ slot: ReminderSlot, title: String) {
        reminder = slot == .off ? nil : (slot, title)
    }

    func clearAll() { reminder = nil }
}

// MARK: - Exercise detection

enum DetectionAvailability: Equatable {
    case unavailable
    case permissionDenied
    case ready
}

@MainActor
protocol ExerciseDetectionService: AnyObject {
    var availability: DetectionAvailability { get }
    /// Body points in normalised image coordinates (0…1, origin top left).
    var joints: [BodyJoint: CGPoint] { get }
    /// Reps detected in the current set.
    var reps: Int { get }
    func start(exercise: ExerciseKind)
    func stop()
}

/// Temporary until Phase 6 (camera and watch detection). Detection is never
/// available, so the coach screen falls back to manual rep entry.
@MainActor
@Observable
final class UnavailableExerciseDetection: ExerciseDetectionService {
    let availability = DetectionAvailability.unavailable
    let joints: [BodyJoint: CGPoint] = [:]
    let reps = 0

    func start(exercise: ExerciseKind) {}
    func stop() {}
}
