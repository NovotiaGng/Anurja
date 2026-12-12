import Foundation
import Testing
@testable import AnurjaKit

// Synthetic test data only, built in code for these checks.

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()
private let today = calendar.date(from: DateComponents(year: 2026, month: 3, day: 2, hour: 8))!

private func day(_ offset: Int, hour: Int = 7) -> Date {
    calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: today))!.addingTimeInterval(
        Double(hour) * 3600)
}

/// One sample a day for `days` days before today, alternating around `mean`.
private func history(
    _ kind: VitalKind, mean: Double, spread: Double, days: Int = 28, source: String = "watch"
) -> [VitalSample] {
    (1...days).map {
        VitalSample(
            kind: kind, value: mean + ($0.isMultiple(of: 2) ? spread : -spread), date: day(-$0), sourceID: source)
    }
}

private func session(daysAgo: Int, minutes: Double, rpe: Int) -> Workout {
    let start = day(-daysAgo, hour: 18)
    return Workout(
        title: "Session", sessionType: .strength, isPlanned: true, mode: .setsRepsLoad, start: start,
        end: start.addingTimeInterval(minutes * 60), rpe: rpe)
}

@Suite("Training load")
struct TrainingLoadTests {
    @Test func acuteAndChronicAreDailyAverages() {
        // 60 min x RPE 5 = 300 every day for 28 days.
        let workouts = (0..<28).map { session(daysAgo: $0, minutes: 60, rpe: 5) }
        let load = TrainingLoad(workouts: workouts, on: today, calendar: calendar)
        #expect(load.acute == 300)
        #expect(load.chronic == 300)
        #expect(load.ratio == 1)
        #expect(!load.isProvisional)
    }

    @Test func spikeRaisesTheRatio() {
        let base = (7..<28).map { session(daysAgo: $0, minutes: 60, rpe: 5) }
        let hardWeek = (0..<7).map { session(daysAgo: $0, minutes: 90, rpe: 8) }
        let load = TrainingLoad(workouts: base + hardWeek, on: today, calendar: calendar)
        #expect(load.acute == 720)
        #expect((load.ratio ?? 0) > 1.5)
    }

    @Test func shortHistoryIsProvisionalAndNoRPEIsIgnored() {
        var workouts = (0..<10).map { session(daysAgo: $0, minutes: 30, rpe: 6) }
        workouts.append(
            Workout(
                title: "No effort", sessionType: .strength, isPlanned: false, mode: .setsRepsLoad, start: day(-20),
                end: day(-20).addingTimeInterval(3600)))
        let load = TrainingLoad(workouts: workouts, on: today, calendar: calendar)
        #expect(load.daysOfHistory == 10)
        #expect(load.isProvisional)
    }

    @Test func noWorkoutsMeansNoRatio() {
        #expect(TrainingLoad(workouts: [], on: today, calendar: calendar).ratio == nil)
    }
}

@Suite("Baselines")
struct BaselineTests {
    @Test func needsSevenDaysFromOneDevice() {
        let six = history(.heartRateVariability, mean: 60, spread: 4, days: 6)
        #expect(Baseline(samples: six, sourceID: "watch", before: today, calendar: calendar) == nil)
        let full = history(.heartRateVariability, mean: 60, spread: 4)
        let baseline = Baseline(samples: full, sourceID: "watch", before: today, calendar: calendar)
        #expect(baseline?.mean == 60)
        #expect(baseline?.days == 28)
    }

    @Test func otherDevicesAndLowQualityAreLeftOut() {
        var samples = history(.heartRateVariability, mean: 60, spread: 4)
        samples += history(.heartRateVariability, mean: 120, spread: 4, source: "old-strap")
        samples.append(
            VitalSample(
                kind: .heartRateVariability, value: 400, date: day(-3, hour: 9), sourceID: "watch", isLowQuality: true))
        #expect(Baseline(samples: samples, sourceID: "watch", before: today, calendar: calendar)?.mean == 60)
    }

    @Test func newDeviceStartsANewBaseline() {
        var samples = history(.heartRateVariability, mean: 60, spread: 4, source: "old-watch")
        samples.append(VitalSample(kind: .heartRateVariability, value: 70, date: day(0), sourceID: "new-watch"))
        #expect(Baseline.currentSource(in: samples) == "new-watch")
        // Only one day from the new watch, so there is no baseline yet.
        #expect(Baseline(samples: samples, sourceID: "new-watch", before: today, calendar: calendar) == nil)
    }

    @Test func standardDeviationHasAFloor() {
        let flat = history(.restingHeartRate, mean: 50, spread: 0)
        #expect(Baseline(samples: flat, sourceID: "watch", before: today, calendar: calendar)?.standardDeviation == 2.5)
    }
}

@Suite("Readiness")
struct ReadinessTests {
    private func inputs(
        hrvToday: Double = 60, rhrToday: Double = 50, sleep: Double = 7.5, workouts: [Workout] = []
    ) -> ReadinessInputs {
        ReadinessInputs(
            sleep: SleepSummary(asleepHours: sleep),
            hrvSamples: history(.heartRateVariability, mean: 60, spread: 4) + [
                VitalSample(kind: .heartRateVariability, value: hrvToday, date: day(0), sourceID: "watch")
            ],
            restingHeartRateSamples: history(.restingHeartRate, mean: 50, spread: 2) + [
                VitalSample(kind: .restingHeartRate, value: rhrToday, date: day(0), sourceID: "watch")
            ],
            workouts: workouts)
    }

    @Test func aNormalDayIsGreen() {
        let snapshot = ReadinessEngine.score(inputs(), on: today, calendar: calendar)
        #expect(snapshot?.score == 75)
        #expect(snapshot?.band == .green)
        #expect(snapshot?.missingInputs == [.trainingLoad, .nutrition, .environment])
    }

    @Test func poorRecoveryLowersTheScoreAndSaysWhy() throws {
        let snapshot = try #require(
            ReadinessEngine.score(inputs(hrvToday: 45, rhrToday: 58, sleep: 5), on: today, calendar: calendar))
        #expect(snapshot.score < 45)
        #expect(snapshot.band == .red)
        #expect(snapshot.drivers.allSatisfy { $0.impact < 0 })
        let hrv = try #require(snapshot.drivers.first { $0.input == .hrv })
        #expect(hrv.value == 45)
        #expect(hrv.baseline == 60)
    }

    @Test func goodSleepHelps() throws {
        let rested = try #require(ReadinessEngine.score(inputs(sleep: 9), on: today, calendar: calendar))
        #expect(rested.score > 75)
        #expect(rested.drivers.first?.input == .sleep)
    }

    @Test func needsTwoRecoverySignals() {
        let onlySleep = ReadinessInputs(sleep: SleepSummary(asleepHours: 8), waterAdherence: 1)
        #expect(ReadinessEngine.score(onlySleep, on: today, calendar: calendar) == nil)
    }

    @Test func provisionalLoadCountsAtHalfWeight() throws {
        let recent = (0..<5).map { session(daysAgo: $0, minutes: 60, rpe: 6) }
        let snapshot = try #require(ReadinessEngine.score(inputs(workouts: recent), on: today, calendar: calendar))
        #expect(snapshot.lowQualityInputs == [.trainingLoad])
        #expect(!snapshot.missingInputs.contains(.trainingLoad))
    }

    @Test func scoreStaysInRange() {
        let worst = ReadinessEngine.score(inputs(hrvToday: 5, rhrToday: 120, sleep: 1), on: today, calendar: calendar)
        #expect(worst?.score == 0)
        let best = ReadinessEngine.score(inputs(hrvToday: 200, rhrToday: 30, sleep: 12), on: today, calendar: calendar)
        #expect(best?.score == 100)
    }

    @Test func loadScoreFavoursTheSweetSpot() {
        #expect(ReadinessEngine.loadScore(ratio: 1.0) > ReadinessEngine.loadScore(ratio: 1.6))
        #expect(ReadinessEngine.loadScore(ratio: 1.0) > ReadinessEngine.loadScore(ratio: 0.6))
    }

    @Test func nutritionAndRoomCount() throws {
        var input = inputs()
        input.waterAdherence = 0.5
        input.kcalEaten = 2000
        input.kcalTarget = 2000...2400
        input.bedroomTemperatureCelsius = 28
        let snapshot = try #require(ReadinessEngine.score(input, on: today, calendar: calendar))
        #expect(snapshot.missingInputs == [.trainingLoad])
        #expect(try #require(snapshot.drivers.first { $0.input == .environment }).impact < 0)
        #expect(try #require(snapshot.drivers.first { $0.input == .nutrition }).value == 0.75)
    }

    @Test func alertsUseThePersonsOwnBaseline() {
        let alerts = BaselineAlert.check(inputs(hrvToday: 40, rhrToday: 60), on: today, calendar: calendar)
        #expect(alerts.contains(.restingHeartRateHigh(value: 60, baseline: 50)))
        #expect(alerts.contains(.hrvLow(value: 40, baseline: 60)))
        #expect(BaselineAlert.check(inputs(), on: today, calendar: calendar).isEmpty)
    }
}

@Suite("Normalisation")
struct NormalizationTests {
    private let sources = [
        DataSource(id: "watch", name: "Watch", route: .healthKit, isPrimary: true, lastSync: nil, types: [:]),
        DataSource(id: "strap", name: "Strap", route: .bluetoothHeartRate, isPrimary: false, lastSync: nil, types: [:]),
        DataSource(
            id: "ring", name: "Ring", route: .vendorCloud, isPrimary: false, lastSync: nil,
            types: [.sleep: DataTypeSetting(isEnabled: false)])
    ]

    @Test func strapWinsHeartRateDuringASession() {
        let evening = day(0, hour: 18)
        let samples = [
            VitalSample(kind: .heartRate, value: 150, date: evening, sourceID: "watch"),
            VitalSample(kind: .heartRate, value: 152, date: evening.addingTimeInterval(1), sourceID: "strap")
        ]
        let inSession = WearableNormalizer.merge(
            samples, sources: sources, sessions: [DateInterval(start: evening.addingTimeInterval(-60), duration: 3600)],
            calendar: calendar)
        #expect(inSession.kept.map(\.sourceID) == ["strap"])
        #expect(inSession.references.map(\.sourceID) == ["watch"])
        let outside = WearableNormalizer.merge(samples, sources: sources, calendar: calendar)
        #expect(outside.kept.map(\.sourceID) == ["watch"])
    }

    @Test func primaryDeviceWinsOvernightAndSwitchedOffTypesAreDropped() {
        let samples = [
            VitalSample(kind: .heartRateVariability, value: 55, date: day(0, hour: 3), sourceID: "watch"),
            VitalSample(kind: .heartRateVariability, value: 80, date: day(0, hour: 4), sourceID: "ring"),
            VitalSample(kind: .sleep, value: 7, date: day(0, hour: 6), sourceID: "ring")
        ]
        let merged = WearableNormalizer.merge(samples, sources: sources, calendar: calendar)
        #expect(merged.kept.map(\.value) == [55])
        #expect(merged.references.map(\.value) == [80])
    }

    @Test func implausibleReadingsAreFlagged() {
        let flagged = WearableNormalizer.flagQuality([
            VitalSample(kind: .heartRate, value: 300, date: today, sourceID: "watch"),
            VitalSample(kind: .heartRate, value: 70, date: today, sourceID: "watch")
        ])
        #expect(flagged.map(\.isLowQuality) == [true, false])
    }

    @Test func overlappingWorkoutsKeepTheAnurjaRecording() {
        let mine = session(daysAgo: 1, minutes: 60, rpe: 6)
        var imported = mine
        imported.id = UUID()
        imported.start = mine.start.addingTimeInterval(120)
        imported.sourceID = "ring"
        let separate = session(daysAgo: 2, minutes: 60, rpe: 6)
        let result = WearableNormalizer.dedupe([imported, mine, separate], sources: sources)
        #expect(Set(result.kept.map(\.id)) == [mine.id, separate.id])
        #expect(result.references.map(\.id) == [imported.id])
    }
}

/// A test double for Apple Health returning fixed synthetic values.
private struct FixedHealth: HealthDataProvider {
    var samplesByKind: [VitalKind: [VitalSample]]
    var sleep: SleepSummary?
    var isAvailable: Bool { true }
    func requestAuthorization() async -> Bool { true }
    func samples(_ kind: VitalKind, from start: Date, to end: Date) async -> [VitalSample] {
        (samplesByKind[kind] ?? []).filter { $0.date >= start && $0.date <= end }
    }
    func lastNightSleep() async -> SleepSummary? { sleep }
    func activity(on day: Date) async -> ActivitySummary? { nil }
    func save(_ workout: Workout) async -> Bool { true }
    func save(_ meal: MealEntry) async -> Bool { true }
    func save(_ water: WaterEntry) async -> Bool { true }
    func observeChanges(_ handler: @escaping @Sendable () -> Void) {}
}

@Suite("Readiness provider")
@MainActor
struct ReadinessProviderTests {
    @Test func gathersInputsFromTheServices() async throws {
        let health = FixedHealth(
            samplesByKind: [
                .heartRateVariability: history(.heartRateVariability, mean: 60, spread: 4) + [
                    VitalSample(kind: .heartRateVariability, value: 60, date: day(0), sourceID: "watch")
                ],
                .restingHeartRate: history(.restingHeartRate, mean: 50, spread: 2) + [
                    VitalSample(kind: .restingHeartRate, value: 50, date: day(0), sourceID: "watch")
                ]
            ], sleep: SleepSummary(asleepHours: 7.5))
        let nutrition = InMemoryNutritionRepository(water: [WaterEntry(date: day(-1, hour: 12), millilitres: 1000)])
        let profiles = InMemoryProfileStore(UserProfile(weightKg: 50))
        let provider = EngineReadinessProvider(
            health: health, workouts: InMemoryWorkoutRepository(), nutrition: nutrition, profiles: profiles,
            home: UnavailableHome(), calendar: calendar
        ) { (nil, HeatAlertLimits()) }
        let inputs = await provider.inputs(on: today)
        #expect(inputs.waterAdherence == 0.5)
        let snapshot = try #require(await provider.readiness(on: today))
        #expect(snapshot.missingInputs == [.trainingLoad, .environment])
    }
}
