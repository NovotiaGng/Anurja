import Foundation
import Testing
@testable import AnurjaKit

@Suite("Libraries")
struct LibraryTests {
    @Test func sportLibraryCoversStarterSports() {
        #expect(SportLibrary.all.count == 21)
        #expect(Set(SportLibrary.all.map(\.id)).count == SportLibrary.all.count)
        for sport in SportLibrary.all {
            #expect(!sport.loggingModes.isEmpty, "\(sport.id) has no logging mode")
            #expect(!sport.metrics.isEmpty)
        }
    }

    @Test func everyReferencedExerciseExists() {
        let ids = Set(ExerciseLibrary.all.map(\.id))
        #expect(ids.count == ExerciseLibrary.all.count, "duplicate exercise id")
        for sport in SportLibrary.all {
            for id in sport.exerciseIDs { #expect(ids.contains(id), "\(sport.id) → \(id)") }
        }
        for program in ProgramLibrary.all {
            for session in program.sessions {
                for item in session.items {
                    #expect(ids.contains(item.exerciseID), "\(program.id) → \(item.exerciseID)")
                }
            }
        }
    }

    @Test func everyExerciseUsesKnownEquipment() {
        let equipment = Set(EquipmentLibrary.all.map(\.id))
        for exercise in ExerciseLibrary.all {
            #expect(!exercise.equipmentIDs.isEmpty)
            for id in exercise.equipmentIDs { #expect(equipment.contains(id), "\(exercise.id) → \(id)") }
        }
    }

    @Test func substitutesShareTheMovementPattern() throws {
        let squat = try #require(ExerciseLibrary.exercise(id: "back_squat"))
        let subs = ExerciseLibrary.substitutes(for: squat)
        #expect(!subs.isEmpty)
        #expect(subs.allSatisfy { $0.pattern == .squat })
        let withoutRack = ExerciseLibrary.substitutes(for: squat, excluding: ["leg_press"])
        #expect(!withoutRack.contains { $0.equipmentIDs == ["leg_press"] })
    }

    @Test func firstDetectableSetIsSmall() {
        #expect((5...8).contains(ExerciseLibrary.detectable.count))
    }

    @Test func foodDatabaseSearch() {
        #expect(!FoodDatabase.all.isEmpty)
        #expect(FoodDatabase.search("dal").contains { $0.id == "rice_dal" })
        #expect(FoodDatabase.search("", category: "Rice dishes").allSatisfy { $0.category == "Rice dishes" })
    }
}

@Suite("Workouts")
struct WorkoutTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func sessionLoadIsDurationTimesRPE() {
        let workout = Workout(
            title: "Run", sessionType: .conditioning, isPlanned: false, mode: .distancePace, start: start,
            end: start.addingTimeInterval(45 * 60), rpe: 6)
        #expect(workout.sessionLoad == 270)
        #expect(
            Workout(
                title: "No RPE", sessionType: .strength, isPlanned: false, mode: .setsRepsLoad, start: start, end: start
            ).sessionLoad == nil)
    }

    @Test func personalBestsUseEstimatedOneRepMaxAndValidAttempts() {
        let first = Workout(
            title: "A", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad, start: start,
            end: start.addingTimeInterval(3600),
            sets: [LoggedSet(exerciseID: "back_squat", reps: 5, loadKg: 100)])
        let second = Workout(
            title: "B", event: "Long jump", sessionType: .technique, isPlanned: true, mode: .attempts,
            start: start.addingTimeInterval(86_400), end: start.addingTimeInterval(90_000),
            sets: [LoggedSet(exerciseID: "back_squat", reps: 3, loadKg: 110)],
            attempts: [Attempt(result: 6.2, unit: .metres), Attempt(result: 6.9, unit: .metres, isFoul: true)])
        let bests = PersonalBests.compute([first, second])
        let squat = bests.first { $0.kind == .estimatedOneRepMax(exerciseID: "back_squat") }
        #expect(squat?.value == 110 * (1 + 3.0 / 30))
        #expect(bests.first { $0.kind == .bestAttempt(event: "Long jump") }?.value == 6.2)
        #expect(PersonalBests.new(in: second, history: [first, second]).count == 2)
        #expect(PersonalBests.new(in: first, history: [first, second]).isEmpty == false)
    }

    @Test func weeklyGoalsCountMinutesAndStrengthDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 8))!
        let workouts = [
            Workout(
                title: "Lift", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad, start: monday,
                end: monday.addingTimeInterval(3600)),
            Workout(
                title: "Lift 2", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad,
                start: monday.addingTimeInterval(7200), end: monday.addingTimeInterval(9000)),
            Workout(
                title: "Run", sessionType: .conditioning, isPlanned: false, mode: .distancePace,
                start: monday.addingTimeInterval(2 * 86_400), end: monday.addingTimeInterval(2 * 86_400 + 1800))
        ]
        let goals = WeeklyGoals(workouts: workouts, weekContaining: monday, calendar: calendar)
        #expect(goals.activeMinutes == 120)
        #expect(goals.strengthDays == 1)
    }

    @Test func csvEscapesTextFields() {
        let workout = Workout(
            title: "Squat, heavy", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad, start: start,
            end: start.addingTimeInterval(600), note: "said \"good\"")
        let csv = WorkoutExport.csv([workout])
        #expect(csv.contains("\"Squat, heavy\""))
        #expect(csv.contains("\"said \"\"good\"\"\""))
        #expect(csv.split(separator: "\n").count == 2)
    }

    @Test func programSessionRotatesOnTrainingDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let program = try #require(ProgramLibrary.program(id: "beginner_full_body"))
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9))!
        #expect(program.session(on: monday, calendar: calendar)?.name == "Full body A")
        #expect(program.session(on: monday.addingTimeInterval(86_400), calendar: calendar) == nil)
        #expect(program.session(on: monday.addingTimeInterval(2 * 86_400), calendar: calendar)?.name == "Full body B")
    }
}

@Suite("Profile and guidance")
struct ProfileTests {
    @Test func cautionAnswersGetTheGentleProgram() {
        var profile = UserProfile(goal: .buildMuscle, experience: .regular, daysPerWeek: 6)
        #expect(StarterPlan.program(for: profile).id == "push_pull_legs")
        profile.questionnaireYes = [.chestPain]
        #expect(StarterPlan.program(for: profile).id == "gentle_start")
    }

    @Test func homeUsersGetAHomeProgram() {
        let profile = UserProfile(goal: .getStronger, location: .home)
        #expect(StarterPlan.program(for: profile).locations.contains(.home))
    }

    @Test func athletesGetASportProgram() {
        let profile = UserProfile(mode: .athlete, experience: .regular, primarySportID: "powerlifting")
        #expect(StarterPlan.program(for: profile).id == "powerlifting_12_week")
    }

    @Test func nutritionTargetsHaveAFloorAndNeedWeight() {
        #expect(NutritionTargets(profile: UserProfile()).proteinGrams == nil)
        let small = UserProfile(
            birthYear: 1990, sex: .female, heightCm: 150, weightKg: 45, goal: .loseFat, daysPerWeek: 1)
        let targets = NutritionTargets(profile: small)
        #expect((targets.kcal?.lowerBound ?? 0) >= NutritionTargets.minimumKcal)
        #expect(targets.proteinGrams == 72...99)
        #expect(targets.waterMillilitres == 2000)
    }

    @Test func minorsAreDetected() {
        let year = Calendar.current.component(.year, from: Date())
        #expect(UserProfile(birthYear: year - 15).isMinor)
        #expect(!UserProfile(birthYear: year - 30).isMinor)
    }

    @Test func quietHoursWrapMidnight() {
        let hours = QuietHours(startHour: 22, endHour: 7)
        #expect(hours.contains(hour: 23) && hours.contains(hour: 3))
        #expect(!hours.contains(hour: 12))
    }

    @Test func readinessBands() {
        #expect(ReadinessBand(score: 80) == .green)
        #expect(ReadinessBand(score: 50) == .amber)
        #expect(ReadinessBand(score: 20) == .red)
        #expect(abs(ReadinessInput.allCases.reduce(0) { $0 + $1.weight } - 1) < 0.0001)
    }
}

@Suite("Equipment tags")
struct TagTests {
    @Test func payloadRoundTrips() {
        let payload = EquipmentTag.payload(for: "leg_press", gymID: "srm")
        #expect(EquipmentTag.equipmentID(from: payload) == "leg_press")
        #expect(EquipmentTag.equipmentID(from: "rower") == "rower")
        #expect(EquipmentTag.equipmentID(from: "anurja://equipment/unknown") == nil)
    }

    @Test @MainActor func repositorySaveIsIdempotent() {
        let repo = InMemoryWorkoutRepository()
        let workout = Workout(
            title: "A", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad, start: Date(), end: Date())
        repo.save(workout)
        repo.save(workout)
        #expect(repo.workouts().count == 1)
    }
}

@Suite("Recorder")
@MainActor
struct RecorderTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func pauseIsExcludedFromDuration() {
        let recorder = WorkoutRecorder(
            plan: WorkoutPlan(title: "Run", sessionType: .conditioning, isPlanned: false, mode: .distancePace),
            now: start)
        recorder.pause(at: start.addingTimeInterval(600))
        recorder.resume(at: start.addingTimeInterval(900))
        let workout = recorder.finish(rpe: 5, note: "", at: start.addingTimeInterval(1500))
        #expect(workout.duration == 1200)
        #expect(workout.sessionLoad == 100)
    }

    @Test func loggingAllSetsAdvancesAndStartsRest() {
        let plan = WorkoutPlan(
            title: "A", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad,
            items: [
                Prescription("back_squat", sets: 2, reps: "5", rest: 120),
                Prescription("bench_press", sets: 2, reps: "5")
            ])
        let recorder = WorkoutRecorder(plan: plan, now: start)
        recorder.logSet(LoggedSet(exerciseID: "back_squat", reps: 5, loadKg: 80), now: start)
        #expect(recorder.restEndsAt == start.addingTimeInterval(120))
        #expect(recorder.currentIndex == 0)
        recorder.logSet(LoggedSet(exerciseID: "back_squat", reps: 5, loadKg: 80), now: start)
        #expect(recorder.currentPrescription?.exerciseID == "bench_press")
        #expect(recorder.comparison.map(\.doneSets) == [2, 0])
    }

    @Test func copyLastSessionKeepsExerciseOrder() {
        let workout = Workout(
            title: "Legs", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad, start: start, end: start,
            sets: [
                LoggedSet(exerciseID: "back_squat", reps: 5), LoggedSet(exerciseID: "back_squat", reps: 5),
                LoggedSet(exerciseID: "leg_curl", reps: 12)
            ])
        let plan = WorkoutPlan(repeating: workout)
        #expect(plan.items.map(\.exerciseID) == ["back_squat", "leg_curl"])
        #expect(plan.items.first?.sets == 2)
        #expect(WorkoutRecorder.lastSet(of: "leg_curl", in: [workout])?.reps == 12)
    }

    @Test func splitsMeasureFromThePreviousMark() {
        let recorder = WorkoutRecorder(
            plan: WorkoutPlan(title: "Swim", sessionType: .conditioning, isPlanned: false, mode: .poolLaps), now: start)
        recorder.markSplit(distanceMetres: 25, at: start.addingTimeInterval(30))
        recorder.markSplit(distanceMetres: 25, at: start.addingTimeInterval(65))
        #expect(recorder.splits.map(\.seconds) == [30, 35])
        #expect(recorder.finish(rpe: nil, note: "", at: start.addingTimeInterval(70)).totalDistanceMetres == 50)
    }
}
