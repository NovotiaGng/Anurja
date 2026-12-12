import AnurjaKit
import CloudKit
import Foundation
import Observation

/// Read-only views of the model's data, for the screens.
extension AppModel {
    var program: ProgramTemplate? { profile?.program }

    func todaySession(on date: Date = Date()) -> ProgramSession? {
        program?.session(on: date)
    }

    func nextSession(
        after date: Date = Date(), calendar: Calendar = .current
    ) -> (date: Date, session: ProgramSession)? {
        guard let program else { return nil }
        for offset in 0..<8 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: date),
                let session = program.session(on: day, calendar: calendar)
            else { continue }
            if offset == 0,
                workouts.contains(where: { calendar.isDate($0.start, inSameDayAs: date) && $0.title == session.name }) {
                continue
            }
            return (calendar.startOfDay(for: day), session)
        }
        return nil
    }

    func weeklyGoals(now: Date = Date()) -> WeeklyGoals {
        WeeklyGoals(workouts: workouts, weekContaining: now)
    }

    func lastSet(of exerciseID: String) -> LoggedSet? {
        WorkoutRecorder.lastSet(of: exerciseID, in: workouts)
    }

    var personalBests: [PersonalBest] { PersonalBests.compute(workouts) }

    var targets: NutritionTargets? { profile.map(NutritionTargets.init(profile:)) }

    func meals(on date: Date, calendar: Calendar = .current) -> [MealEntry] {
        meals.filter { calendar.isDate($0.date, inSameDayAs: date) }
    }

    func waterMillilitres(on date: Date, calendar: Calendar = .current) -> Int {
        water.filter { calendar.isDate($0.date, inSameDayAs: date) }.reduce(0) { $0 + $1.millilitres }
    }

    func exportCSV() -> String { WorkoutExport.csv(workouts) }

    /// Everything Anurja holds about the person, as JSON (spec 13, DPDP
    /// right of access).
    func exportJSON() -> Data {
        struct Export: Encodable {
            let exported: Date
            let profile: UserProfile?
            let workouts: [Workout]
            let meals: [MealEntry]
            let savedMeals: [MealEntry]
            let water: [WaterEntry]
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return
            (try? encoder.encode(
                Export(
                    exported: Date(), profile: profile, workouts: workouts, meals: meals, savedMeals: savedMeals,
                    water: water))) ?? Data()
    }
}
