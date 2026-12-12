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
        Services(workouts: InMemoryWorkoutRepository(), profiles: InMemoryProfileStore(), nutrition: InMemoryNutritionRepository(),
                 health: UnavailableHealthData(), readiness: UnavailableReadiness(), sync: LocalOnlySync(), squad: EmptySquad(),
                 detection: UnavailableExerciseDetection(), home: UnavailableHome(), tags: UnavailableTags(), devices: NoDeviceConnections(),
                 notifications: UnavailableNotifications(), liveActivity: ActivityKitWorkoutActivity(), companion: UnconnectedCompanionLink(),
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
        services.readiness = EngineReadinessProvider(health: health, workouts: services.workouts, nutrition: services.nutrition, profiles: profiles,
                                                     home: services.home) { (AppSettings.sleepRoomID, AppSettings.heatLimits) }
        services.companion = PhoneWatchLink()
        services.detection = CameraDetection(estimator: makePoseEstimator(), classifier: CoreMLExerciseClassifier(), companion: services.companion)
        return services
    }
}

/// Settings kept in UserDefaults, shared by screens (@AppStorage) and services.
enum AppSettings {
    static let sleepRoomKey = "home.sleepRoomID"
    static let maxTemperatureKey = "gym.maxTemperature"
    static let maxHumidityKey = "gym.maxHumidity"

    static var sleepRoomID: String? { UserDefaults.standard.string(forKey: sleepRoomKey).flatMap { $0.isEmpty ? nil : $0 } }

    static var heatLimits: HeatAlertLimits {
        let defaults = UserDefaults.standard
        let base = HeatAlertLimits()
        return HeatAlertLimits(maxTemperatureCelsius: defaults.object(forKey: maxTemperatureKey) as? Double ?? base.maxTemperatureCelsius,
                               maxHumidityPercent: defaults.object(forKey: maxHumidityKey) as? Double ?? base.maxHumidityPercent)
    }
}

struct FinishedWorkout: Hashable {
    var workout: Workout
    var newBests: [PersonalBest]
    var comparison: [PlannedVersusDone]
}

@MainActor
@Observable
final class AppModel {
    /// The one model the app, its App Intents and Siri shortcuts share.
    static let shared = AppModel(services: .live())

    let services: Services
    private(set) var profile: UserProfile?
    private(set) var workouts: [Workout] = []
    private(set) var meals: [MealEntry] = []
    private(set) var water: [WaterEntry] = []
    private(set) var savedMeals: [MealEntry] = []
    private(set) var readiness: ReadinessSnapshot?
    private(set) var places: [HomePlace] = []
    private(set) var squad: [AthleteSummary] = []
    private(set) var lastHomeError: String?
    var recorder: WorkoutRecorder?
    /// Watch vitals that arrived while a workout was still being recorded.
    private var pendingVitals: SessionVitals?
    /// Readings from a Bluetooth strap during the current workout.
    private var strapHeartRate: [HeartRatePoint] = []
    /// The workout just saved, shown as a summary until dismissed.
    private(set) var finished: FinishedWorkout?

    init(services: Services) {
        self.services = services
        reload()
        services.companion.onLoggedSet = { [weak self] set in
            self?.recorder?.logSet(set)
        }
        services.companion.onVitals = { [weak self] vitals in
            self?.receive(vitals)
        }
        services.companion.activate()
        services.health.observeChanges { [weak self] in
            Task { @MainActor in await self?.refresh() }
        }
        services.devices.onHeartRate = { [weak self] point in
            guard let self, self.recorder != nil else { return }
            self.strapHeartRate.append(point)
        }
        services.sync.onRemoteChange = { [weak self] in
            self?.reload()
        }
    }

    func reload() {
        profile = services.profiles.load()
        workouts = services.workouts.workouts()
        meals = services.nutrition.meals()
        water = services.nutrition.water()
        savedMeals = services.nutrition.savedMeals()
    }

    func refresh(now: Date = Date()) async {
        readiness = await services.readiness.readiness(on: now)
        places = await services.home.places()
        squad = await services.squad.athletes()
        publishGlance(now: now)
        for alert in await services.readiness.alerts(on: now) {
            await services.notifications.alert(id: alert.identifier(on: now), title: alert.title, body: alert.body)
        }
        if !services.sync.shares.isEmpty {
            await services.sync.publish(await athleteSummary(now: now))
        }
    }

    /// What a coach may see, before each coach's own filter is applied.
    func athleteSummary(now: Date = Date()) async -> AthleteSummary {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -14, to: calendar.startOfDay(for: now)) ?? now
        func daily(_ kind: VitalKind) async -> [Double] {
            let samples = await services.health.samples(kind, from: start, to: now)
            return Dictionary(grouping: samples) { calendar.startOfDay(for: $0.date) }
                .sorted { $0.key < $1.key }
                .map { $0.value.map(\.value).reduce(0, +) / Double($0.value.count) }
        }
        let target = targets?.waterMillilitres ?? 0
        let adherence: Double? = target > 0 ? (0..<7).compactMap { offset -> Double? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: now) else { return nil }
            return min(1, Double(waterMillilitres(on: day, calendar: calendar)) / Double(target))
        }.reduce(0, +) / 7 : nil
        return AthleteSummary(id: services.sync.accountName ?? "me", name: profile?.name ?? "", sportID: profile?.primarySportID, readiness: readiness,
                              weeklyLoad: TrainingLoad.weeklyTotals(workouts, weeks: 6, endingOn: now), sleepHours: await daily(.sleep),
                              hrv: await daily(.heartRateVariability), nutritionAdherence: adherence, recentWorkouts: Array(workouts.prefix(10)))
    }

    /// The coach opened an athlete's invitation.
    func acceptShare(_ metadata: CKShare.Metadata) async {
        if await services.squad.accept(metadata) {
            squad = await services.squad.athletes()
        }
    }

    // MARK: Profile

    func completeOnboarding(_ profile: UserProfile) {
        var profile = profile
        if profile.programID == nil { profile.programID = StarterPlan.program(for: profile).id }
        save(profile)
    }

    func save(_ profile: UserProfile) {
        services.profiles.save(profile)
        services.sync.enqueueSave(kind: .profile, key: "me")
        self.profile = profile
        publishGlance()
    }

    func switchMode(to mode: AppMode) {
        guard var profile else { return }
        profile.mode = mode
        save(profile)
    }

    // MARK: Plan

    var program: ProgramTemplate? { profile?.program }

    func todaySession(on date: Date = Date()) -> ProgramSession? {
        program?.session(on: date)
    }

    func nextSession(after date: Date = Date(), calendar: Calendar = .current) -> (date: Date, session: ProgramSession)? {
        guard let program else { return nil }
        for offset in 0..<8 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: date), let session = program.session(on: day, calendar: calendar) else { continue }
            if offset == 0, workouts.contains(where: { calendar.isDate($0.start, inSameDayAs: date) && $0.title == session.name }) { continue }
            return (calendar.startOfDay(for: day), session)
        }
        return nil
    }

    func weeklyGoals(now: Date = Date()) -> WeeklyGoals {
        WeeklyGoals(workouts: workouts, weekContaining: now)
    }

    // MARK: Workouts

    func start(_ plan: WorkoutPlan) {
        strapHeartRate = []
        let recorder = WorkoutRecorder(plan: plan)
        self.recorder = recorder
        services.liveActivity.start(title: plan.title, detail: plan.mode.name, startDate: recorder.start)
    }

    func updateLiveActivity() {
        guard let recorder else { return }
        let detail: String
        if let item = recorder.currentPrescription, let exercise = item.exercise {
            detail = String(localized: "\(exercise.name): set \(recorder.setsDone(for: item.exerciseID) + 1) of \(item.sets)")
        } else {
            detail = recorder.plan.mode.name
        }
        services.liveActivity.update(detail: detail)
    }

    /// Saves the workout and keeps a summary with the personal bests it set.
    func finish(rpe: Int?, note: String) {
        guard let recorder else { return }
        let comparison = recorder.comparison
        var workout = recorder.finish(rpe: rpe, note: note)
        if let vitals = pendingVitals, workout.overlaps(vitals) { workout.apply(vitals, age: profile?.age()) }
        // A chest strap outranks the watch for heart rate during a session (spec 9.3).
        if !strapHeartRate.isEmpty {
            workout.apply(SessionVitals(start: workout.start, end: workout.end, heartRate: strapHeartRate, activeEnergyKilocalories: nil), age: profile?.age())
        }
        pendingVitals = nil
        strapHeartRate = []
        services.workouts.save(workout)
        services.sync.enqueueSave(kind: .workout, key: workout.id.uuidString)
        services.liveActivity.end()
        let health = services.health
        Task { _ = await health.save(workout) }
        self.recorder = nil
        workouts = services.workouts.workouts()
        publishGlance()
        finished = FinishedWorkout(workout: workout, newBests: PersonalBests.new(in: workout, history: workouts), comparison: comparison)
    }

    /// The watch sends its heart rate and energy when its session ends,
    /// which may be before or after the phone's workout is finished.
    func receive(_ vitals: SessionVitals) {
        if recorder != nil {
            pendingVitals = vitals
        } else if var workout = workouts.first(where: { $0.sourceID == nil && $0.overlaps(vitals) }) {
            workout.apply(vitals, age: profile?.age())
            services.workouts.save(workout)
            services.sync.enqueueSave(kind: .workout, key: workout.id.uuidString)
            workouts = services.workouts.workouts()
        }
    }

    func dismissSummary() {
        finished = nil
    }

    func discardWorkout() {
        recorder = nil
        services.liveActivity.end()
    }

    func delete(_ workout: Workout) {
        services.workouts.delete(id: workout.id)
        services.sync.enqueueDeletion(kind: .workout, key: workout.id.uuidString)
        workouts = services.workouts.workouts()
    }

    func lastSet(of exerciseID: String) -> LoggedSet? {
        WorkoutRecorder.lastSet(of: exerciseID, in: workouts)
    }

    var personalBests: [PersonalBest] { PersonalBests.compute(workouts) }

    // MARK: Nutrition and hydration

    var targets: NutritionTargets? { profile.map(NutritionTargets.init(profile:)) }

    func meals(on date: Date, calendar: Calendar = .current) -> [MealEntry] {
        meals.filter { calendar.isDate($0.date, inSameDayAs: date) }
    }

    func waterMillilitres(on date: Date, calendar: Calendar = .current) -> Int {
        water.filter { calendar.isDate($0.date, inSameDayAs: date) }.reduce(0) { $0 + $1.millilitres }
    }

    func logWater(_ millilitres: Int, at date: Date = Date()) {
        let entry = WaterEntry(date: date, millilitres: millilitres)
        services.nutrition.add(entry)
        services.sync.enqueueSave(kind: .water, key: entry.id.uuidString)
        water = services.nutrition.water()
        let health = services.health
        Task { _ = await health.save(entry) }
        publishGlance()
    }

    func add(_ meal: MealEntry, saveAsFavourite: Bool = false) {
        services.nutrition.save(meal)
        services.sync.enqueueSave(kind: .meal, key: meal.id.uuidString)
        let health = services.health
        Task { _ = await health.save(meal) }
        if saveAsFavourite {
            services.nutrition.saveAsFavourite(meal)
            services.sync.enqueueSave(kind: .favourite, key: SwiftDataStore.favouriteKey(meal))
        }
        meals = services.nutrition.meals()
        savedMeals = services.nutrition.savedMeals()
    }

    func deleteMeal(_ meal: MealEntry) {
        services.nutrition.deleteMeal(id: meal.id)
        services.sync.enqueueDeletion(kind: .meal, key: meal.id.uuidString)
        meals = services.nutrition.meals()
    }

    // MARK: Home view

    func connectHome() async {
        if await services.home.requestAccess() {
            places = await services.home.places()
        }
    }

    func run(_ scene: HomeScene, in place: HomePlace) async {
        do {
            try await services.home.run(sceneID: scene.id, placeID: place.id)
            lastHomeError = nil
        } catch {
            lastHomeError = String(localized: "\(scene.name) could not run. Check it in the Home app.")
        }
    }

    // MARK: Privacy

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
        return (try? encoder.encode(Export(exported: Date(), profile: profile, workouts: workouts, meals: meals, savedMeals: savedMeals, water: water))) ?? Data()
    }

    /// Deletes everything Anurja stores on this device (spec 13).
    func deleteAllData() {
        services.workouts.deleteAllWorkouts()
        services.nutrition.deleteAllNutrition()
        services.profiles.clear()
        RecordingStore.deleteAll()
        services.notifications.cancelAll()
        let sync = services.sync
        Task { await sync.deleteAllCloudData() }
        recorder = nil
        readiness = nil
        reload()
        publishGlance()
    }

    // MARK: Glances

    func publishGlance(now: Date = Date()) {
        let next = nextSession(after: now)
        let snapshot = GlanceSnapshot(readinessScore: readiness?.score, readinessBand: readiness?.band, nextSessionName: next?.session.name, nextSessionDate: next?.date,
                                      waterMillilitres: waterMillilitres(on: now), waterTarget: targets?.waterMillilitres ?? 0)
        services.glance.save(snapshot)
        services.companion.send(snapshot, todaySession: todaySession(on: now))
        reloadWidgets()
    }
}
