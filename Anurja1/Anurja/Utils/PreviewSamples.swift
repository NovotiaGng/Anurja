#if DEBUG
import AnurjaKit
import CloudKit
import Foundation

// PREVIEW SAMPLE DATA. Used only by SwiftUI previews; compiled out of
// release builds. None of these values are real measurements.

extension AppModel {
    static func preview(onboarded: Bool = true) -> AppModel {
        let now = Date()
        let profile = UserProfile(
            name: "Sample Athlete", birthYear: 1998, sex: .female, heightCm: 165, weightKg: 60, mode: .athlete,
            goal: .getStronger,
            experience: .regular, daysPerWeek: 3, primarySportID: "powerlifting", programID: "beginner_full_body")
        let squatWeek = Workout(
            title: "Full body A", trainingType: .strength, sessionType: .strength, isPlanned: true, mode: .setsRepsLoad,
            start: now.addingTimeInterval(-2 * 86_400), end: now.addingTimeInterval(-2 * 86_400 + 3300), rpe: 7,
            note: "Sample session",
            sets: [
                LoggedSet(exerciseID: "back_squat", reps: 5, loadKg: 60),
                LoggedSet(exerciseID: "back_squat", reps: 5, loadKg: 62.5),
                LoggedSet(exerciseID: "bench_press", reps: 8, loadKg: 35)
            ])
        let run = Workout(
            title: "Easy run", sessionType: .conditioning, isPlanned: false, mode: .distancePace,
            start: now.addingTimeInterval(-86_400), end: now.addingTimeInterval(-86_400 + 1800), rpe: 4,
            distanceMetres: 5000)
        let services = Services(
            workouts: InMemoryWorkoutRepository([squatWeek, run]),
            profiles: InMemoryProfileStore(onboarded ? profile : nil),
            nutrition: InMemoryNutritionRepository(
                meals: FoodDatabase.all.prefix(2).map { MealEntry(food: $0, servings: 1, slot: .breakfast, date: now) },
                water: [WaterEntry(date: now, millilitres: 750)]),
            health: UnavailableHealthData(), readiness: PreviewReadiness(), sync: LocalOnlySync(),
            squad: PreviewSquad(),
            detection: UnavailableExerciseDetection(), home: UnavailableHome(), tags: UnavailableTags(),
            devices: NoDeviceConnections(),
            notifications: UnavailableNotifications(), liveActivity: NoLiveActivity(),
            companion: UnconnectedCompanionLink(), glance: PreviewGlance())
        return AppModel(services: services)
    }
}

@MainActor
final class PreviewReadiness: ReadinessProvider {
    func readiness(on date: Date) async -> ReadinessSnapshot? {
        ReadinessSnapshot(
            date: date, score: 74,
            drivers: [
                ReadinessDriver(input: .sleep, impact: 6, value: 7.7),
                ReadinessDriver(input: .trainingLoad, impact: -3, value: 1.4)
            ], missingInputs: [.hrv], lowQualityInputs: [.trainingLoad])
    }

    func alerts(on date: Date) async -> [BaselineAlert] { [] }
}

@MainActor
final class PreviewSquad: SquadService {
    func accept(_ metadata: CKShare.Metadata) async -> Bool { false }

    func athletes() async -> [AthleteSummary] {
        [
            AthleteSummary(
                id: "a", name: "Sample Athlete A", sportID: "cricket",
                readiness: ReadinessSnapshot(date: Date(), score: 82, drivers: []),
                weeklyLoad: [1800, 2100, 2300, 2600], sleepHours: [7.5, 7.0, 8.1], hrv: [62, 65, 60],
                nutritionAdherence: 0.8, recentWorkouts: []),
            AthleteSummary(
                id: "b", name: "Sample Athlete B", sportID: "football",
                readiness: ReadinessSnapshot(date: Date(), score: 51, drivers: []),
                weeklyLoad: [2000, 2000, 3100, 3400], sleepHours: [6.2, 5.9, 6.5], hrv: [48, 44, 41],
                nutritionAdherence: 0.55, recentWorkouts: []),
            AthleteSummary(
                id: "c", name: "Sample Athlete C", sportID: "athletics",
                readiness: ReadinessSnapshot(date: Date(), score: 33, drivers: []),
                weeklyLoad: [1500, 1700, 1600, 2900], sleepHours: [5.1, 5.6, 5.0], hrv: [39, 35, 33],
                nutritionAdherence: nil, recentWorkouts: [])
        ]
    }
}

struct PreviewGlance: GlanceStore {
    func load() -> GlanceSnapshot? { nil }
    func save(_ snapshot: GlanceSnapshot) {}
}
#endif
