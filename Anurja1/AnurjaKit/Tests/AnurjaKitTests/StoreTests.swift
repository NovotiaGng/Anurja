import Foundation
import Testing
@testable import AnurjaKit

// Synthetic test data only.

@Suite("SwiftData store")
@MainActor
struct StoreTests {
    private func workout(_ title: String, at start: Date) -> Workout {
        Workout(
            title: title, sessionType: .strength, isPlanned: false, mode: .setsRepsLoad, start: start,
            end: start.addingTimeInterval(1800), rpe: 5)
    }

    @Test func savingTheSameWorkoutTwiceKeepsOne() throws {
        let store = try SwiftDataStore(inMemory: true)
        var first = workout("Legs", at: Date(timeIntervalSince1970: 1_000_000))
        store.save(first)
        first.note = "edited"
        store.save(first)
        #expect(store.workouts().count == 1)
        #expect(store.workouts().first?.note == "edited")
    }

    @Test func workoutsComeBackNewestFirstAndDelete() throws {
        let store = try SwiftDataStore(inMemory: true)
        let old = workout("Old", at: Date(timeIntervalSince1970: 1_000_000))
        let new = workout("New", at: Date(timeIntervalSince1970: 2_000_000))
        store.save(old)
        store.save(new)
        #expect(store.workouts().map(\.title) == ["New", "Old"])
        store.delete(id: new.id)
        #expect(store.workouts().map(\.title) == ["Old"])
    }

    @Test func profileNutritionAndDeleteEverything() throws {
        let store = try SwiftDataStore(inMemory: true)
        store.save(UserProfile(name: "Sample", mode: .everyday, goal: .stayHealthy))
        let meal = MealEntry(
            date: Date(), slot: .lunch, name: "Sample meal", kcal: 500, protein: 20, carbs: 60, fat: 15)
        store.save(meal)
        store.saveAsFavourite(meal)
        store.saveAsFavourite(meal)
        store.add(WaterEntry(date: Date(), millilitres: 250))
        store.save(workout("Legs", at: Date()))
        #expect(store.load()?.name == "Sample")
        #expect(store.savedMeals().count == 1)
        #expect(store.exportAll().keys.sorted() == ["favourite", "meal", "profile", "water", "workout"])
        store.deleteAllNutrition()
        #expect(store.meals().isEmpty && store.water().isEmpty && store.savedMeals().isEmpty)
        #expect(store.workouts().count == 1)
        store.deleteAllData()
        #expect(store.load() == nil)
        #expect(store.workouts().isEmpty)
    }

    @Test func remoteChangesApplyByKindAndKey() throws {
        let store = try SwiftDataStore(inMemory: true)
        let workout = workout("From iPad", at: Date(timeIntervalSince1970: 3_000_000))
        let payload = try JSONEncoder().encode(workout)
        store.applyRemote(kind: .workout, key: workout.id.uuidString, date: workout.start, payload: payload)
        store.applyRemote(kind: .workout, key: workout.id.uuidString, date: workout.start, payload: payload)
        #expect(store.workouts().map(\.title) == ["From iPad"])
        #expect(store.keys().count == 1)
        #expect(store.record(kind: .workout, key: workout.id.uuidString)?.payload == payload)
        store.deleteRemote(kind: .workout, key: workout.id.uuidString)
        #expect(store.workouts().isEmpty)
    }
}

@Suite("Quiet hours")
struct QuietHoursTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return calendar
    }

    private func at(_ hour: Int, day: Int = 2) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: 30))!
    }

    @Test func overnightQuietHoursHoldAlertsUntilMorning() {
        let quiet = QuietHours(startHour: 22, endHour: 7)
        #expect(quiet.nextAllowed(after: at(12), calendar: calendar) == at(12))
        #expect(
            quiet.nextAllowed(after: at(23), calendar: calendar) == calendar.date(
                from: DateComponents(year: 2026, month: 3, day: 3, hour: 7))!)
        #expect(
            quiet.nextAllowed(after: at(3), calendar: calendar) == calendar.date(
                from: DateComponents(year: 2026, month: 3, day: 2, hour: 7))!)
    }

    @Test func alertIDsAreDaily() {
        let alert = BaselineAlert.loadSpike(ratio: 1.8)
        #expect(alert.identifier(on: at(9), calendar: calendar) == "alert.load.2026-3-2")
        #expect(
            alert.identifier(on: at(9), calendar: calendar) != alert.identifier(on: at(9, day: 3), calendar: calendar))
    }
}

@Suite("Heart rate zones")
struct HeartRateZoneTests {
    @Test func zonesCountTimeUntilTheNextReading() {
        let start = Date(timeIntervalSince1970: 0)
        // Max 200: 110 bpm is zone 1 (55%), 150 is zone 3 (75%), 185 is zone 5.
        let points = [
            HeartRatePoint(date: start, bpm: 110), HeartRatePoint(date: start.addingTimeInterval(10), bpm: 150),
            HeartRatePoint(date: start.addingTimeInterval(20), bpm: 185),
            HeartRatePoint(date: start.addingTimeInterval(500), bpm: 80)
        ]
        #expect(
            HeartRateZones.seconds(points, maxHeartRate: 200, end: start.addingTimeInterval(600)) == [10, 0, 10, 0, 30])
    }

    @Test func vitalsFillTheWorkout() {
        let start = Date(timeIntervalSince1970: 0)
        var workout = Workout(
            title: "Run", sessionType: .conditioning, isPlanned: false, mode: .distancePace, start: start,
            end: start.addingTimeInterval(600))
        let vitals = SessionVitals(
            start: start, end: start.addingTimeInterval(600),
            heartRate: [
                HeartRatePoint(date: start.addingTimeInterval(5), bpm: 140),
                HeartRatePoint(date: start.addingTimeInterval(15), bpm: 160)
            ], activeEnergyKilocalories: 90)
        #expect(workout.overlaps(vitals))
        workout.apply(vitals, age: 30)
        #expect(workout.averageHeartRate == 150)
        #expect(workout.activeEnergyKilocalories == 90)
        #expect(workout.heartRateZoneSeconds.reduce(0, +) == 40)
    }
}

@Suite("Coach sharing")
struct SharingTests {
    @Test func summaryCarriesOnlyWhatWasShared() {
        let workout = Workout(
            title: "Nets", sessionType: .skillDrills, isPlanned: true, mode: .match, start: Date(), end: Date(),
            note: "private note")
        let full = AthleteSummary(
            id: "me", name: "Sample", sportID: "cricket",
            readiness: ReadinessSnapshot(date: Date(), score: 80, drivers: []),
            weeklyLoad: [100], sleepHours: [7], hrv: [60], nutritionAdherence: 0.9, recentWorkouts: [workout])
        let sleepOnly = CoachShare(
            id: "c", name: "Coach", role: .coach, sharedTypes: [.sleep], sharesWorkouts: false, sharesNutrition: false,
            since: Date())
        let filtered = full.filtered(for: sleepOnly)
        #expect(filtered.sleepHours == [7])
        #expect(filtered.readiness != nil)
        #expect(filtered.hrv.isEmpty && filtered.weeklyLoad.isEmpty && filtered.recentWorkouts.isEmpty)
        #expect(filtered.nutritionAdherence == nil)
        let workoutsOnly = CoachShare(
            id: "t", name: "Trainer", role: .personalTrainer, sharedTypes: [], sharesWorkouts: true,
            sharesNutrition: false, since: Date())
        let trainer = full.filtered(for: workoutsOnly)
        #expect(trainer.readiness == nil)
        #expect(trainer.recentWorkouts.first?.note == "")
    }
}

@Suite("Bluetooth measurements")
struct BluetoothTests {
    @Test func heartRateIn8And16Bits() {
        #expect(BluetoothMeasurement.heartRate(Data([0x00, 72])) == 72)
        #expect(BluetoothMeasurement.heartRate(Data([0x01, 0x2C, 0x01])) == 300)
        // Contact supported (bit 2) but not detected (bit 1 clear): no reading.
        #expect(BluetoothMeasurement.heartRate(Data([0b100, 80])) == nil)
        #expect(BluetoothMeasurement.heartRate(Data([0b110, 80])) == 80)
        #expect(BluetoothMeasurement.heartRate(Data()) == nil)
    }

    @Test func cyclingPowerIsSigned() {
        #expect(BluetoothMeasurement.cyclingPower(Data([0x00, 0x00, 0xFA, 0x00])) == 250)
        #expect(BluetoothMeasurement.cyclingPower(Data([0x00, 0x00, 0xFF, 0xFF])) == -1)
    }

    @Test func indoorBikeFields() {
        // Flags: cadence (bit 2) and power (bit 6) present, speed present (bit 0 clear).
        let flags: UInt16 = (1 << 2) | (1 << 6)
        let data = Data([UInt8(flags & 0xFF), UInt8(flags >> 8), 0xC4, 0x09, 0xB4, 0x00, 0xC8, 0x00])
        let reading = BluetoothMeasurement.indoorBike(data)
        #expect(reading?.speedKilometresPerHour == 25)
        #expect(reading?.cadencePerMinute == 90)
        #expect(reading?.powerWatts == 200)
    }

    @Test func treadmillDistance() {
        let data = Data([0x04, 0x00, 0xE8, 0x03, 0x10, 0x27, 0x00])
        let reading = BluetoothMeasurement.treadmill(data)
        #expect(reading?.speedKilometresPerHour == 10)
        #expect(reading?.distanceMetres == 10_000)
    }
}
