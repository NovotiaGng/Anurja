import Combine
import SwiftUI
import WidgetKit

@MainActor
final class AppState: ObservableObject {
    @Published var stage: Stage = .welcome
    @Published var tab: AppTab = .home
    @Published var watchLink: LinkState = .idle
    @Published var cgmLink: LinkState = .idle
    @Published var didFinishOnboarding = false
    @Published var profile = UserProfile()
    /// Up to seven days of readings, oldest first. Empty until health data arrives.
    @Published var points: [GlucosePoint] = []
    @Published var meals: [MealLog] = []
    @Published var insulinLogs: [InsulinLog] = []
    @Published var checkIns: [HabitCheckIn] = []
    @Published var sessions: [CoachSession] = []
    @Published var plan = HabitPlan()
    @Published var reminder: ReminderSlot = .off
    @Published var gmiHistory: [String: Double] = [:]
    @Published var stepsToday = 0
    @Published var caloriesToday = 0
    @Published var healthSleepHours: Double?
    @Published var coach: ExerciseKind?
    @Published var showWalk = false
    /// Set when logging a missed meal after the fact (e.g. breakfast at 8:30).
    @Published var pendingMealDate: Date?
    @Published var showAddMeal = false
    @Published var showInsulin = false

    let health: any HealthDataProvider
    let detection: any ExerciseDetectionService
    private let repository: any LogRepository
    private let notifications: any NotificationScheduling
    private let link: any CompanionLink

    private var suppressSave = true
    private var saveGeneration = 0
    private var saveTask: Task<Void, Never>?
    private var cancellable: AnyCancellable?
    private var handledWatchIDs: [String] = []
    private let isPreview: Bool

    // MARK: - Derived values

    /// The last 24 hours, used for headline numbers, widgets and the watch.
    var day: [GlucosePoint] { points.within(hours: 24) }

    func points(in range: TimeRange) -> [GlucosePoint] {
        points.within(hours: range.hours)
    }

    var gmi: Double {
        GlucoseTargets.gmi(meanGlucose: points.meanValue)
    }

    var previousGMI: Double? {
        gmiHistory[Self.monthKey(Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date())]
    }

    var loggedMealToday: Bool {
        meals.contains { Calendar.current.isDateInToday($0.date) }
    }

    var walkedToday: Bool {
        checkIns.contains { Calendar.current.isDateInToday($0.date) && $0.did != .notToday }
    }

    var positiveCheckIns: Int {
        checkIns.filter { $0.did != .notToday }.count
    }

    var checkInsThisWeek: Int {
        let calendar = Calendar.current
        return checkIns.filter {
            calendar.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) && $0.did != .notToday
        }.count
    }

    var hardCheckIns: Int {
        checkIns.filter { $0.effort == .hard }.count
    }

    var todayMeals: [MealLog] {
        meals.filter { Calendar.current.isDateInToday($0.date) }.sorted { $0.date > $1.date }
    }

    var todayInsulin: [InsulinLog] {
        insulinLogs.filter { Calendar.current.isDateInToday($0.date) }.sorted { $0.date > $1.date }
    }

    var carbsToday: Int {
        todayMeals.reduce(0) { $0 + $1.carbsEstimate }
    }

    // MARK: - Lifecycle

    init(
        preview: Bool = false,
        health: any HealthDataProvider = UnavailableHealthDataProvider(),
        repository: (any LogRepository)? = nil,
        notifications: (any NotificationScheduling)? = nil,
        link: (any CompanionLink)? = nil,
        detection: (any ExerciseDetectionService)? = nil
    ) {
        isPreview = preview
        self.health = health
        self.repository = repository ?? InMemoryLogRepository()
        self.notifications = notifications ?? InMemoryNotificationScheduler()
        self.link = link ?? UnconnectedCompanionLink()
        self.detection = detection ?? UnavailableExerciseDetection()
        if preview {
            didFinishOnboarding = true
            stage = .main
            watchLink = .connected
            cgmLink = .connected
            profile.name = "Asha Rao"
            profile.age = 41
            profile.takesInsulin = true
            profile.insulinType = .rapid
            // Preview data only (MealLog.samples is never used outside previews).
            meals = [MealLog.previewToday] + MealLog.samples
            checkIns = [HabitCheckIn(did: .yes, feel: .lighter, effort: .easy)]
            suppressSave = false
            return
        }
        if CommandLine.arguments.contains("-resetDemo") {
            self.repository.clear()
        }
        if let saved = self.repository.load(), saved.didFinishOnboarding {
            apply(saved)
        }
        observe()
        self.link.onMeal = { [weak self] food, id in
            self?.addWatchMeal(food: food, id: id)
        }
        self.link.activate()
        suppressSave = false
        if didFinishOnboarding {
            broadcast()
            refreshHealth()
        }
    }

    // MARK: - Onboarding

    func connectWatch() {
        connect(\.watchLink)
    }

    func connectCGM() {
        connect(\.cgmLink)
    }

    /// Watch and CGM data both arrive through Apple Health, so connecting
    /// either one asks for Health access. Stays unconnected if access fails.
    private func connect(_ keyPath: ReferenceWritableKeyPath<AppState, LinkState>) {
        guard self[keyPath: keyPath] == .idle else { return }
        self[keyPath: keyPath] = .connecting
        Task {
            let granted = await health.requestAuthorization()
            self[keyPath: keyPath] = granted ? .connected : .idle
            if granted { await loadHealth() }
        }
    }

    func skipConnect() {
        stage = .aboutYou
    }

    func advance() {
        switch stage {
        case .welcome: stage = .connect
        case .connect: stage = .aboutYou
        case .aboutYou: stage = .allergies
        case .allergies: stage = .insulin
        case .insulin: stage = .medicines
        case .medicines: stage = .allSet
        case .allSet: finishOnboarding()
        case .main: break
        }
    }

    func goBack() {
        switch stage {
        case .connect: stage = .welcome
        case .aboutYou: stage = .connect
        case .allergies: stage = .aboutYou
        case .insulin: stage = .allergies
        case .medicines: stage = .insulin
        case .allSet: stage = .medicines
        default: break
        }
    }

    func finishOnboarding() {
        didFinishOnboarding = true
        tab = .home
        stage = .main
        recordMonthlyGMI()
        repository.save(persisted())
        broadcast()
        Task {
            _ = await notifications.requestAuthorization()
        }
        refreshHealth()
    }

    // MARK: - Clock and health

    func refreshClock() {
        guard stage == .main else { return }
        recordMonthlyGMI()
        broadcast()
        refreshHealth()
    }

    private func refreshHealth() {
        guard !isPreview else { return }
        Task { await loadHealth() }
    }

    private func loadHealth() async {
        let now = Date()
        let fetched = await health.glucose(since: now.addingTimeInterval(-7 * 24 * 3600))
        if !fetched.isEmpty {
            points = fetched
        }
        let startOfDay = Calendar.current.startOfDay(for: now)
        stepsToday = Int(await health.total(.steps, since: startOfDay).rounded())
        caloriesToday = Int(await health.total(.activeEnergyKilocalories, since: startOfDay).rounded())
        healthSleepHours = await health.lastNightSleepHours()
    }

    /// Est. GMI is stored once per calendar month so Home can compare it with
    /// last month.
    private func recordMonthlyGMI() {
        guard !points.isEmpty else { return }
        gmiHistory[Self.monthKey(Date())] = (gmi * 10).rounded() / 10
    }

    static func monthKey(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    // MARK: - Logging

    func addMeal(_ meal: MealLog) {
        meals.insert(meal, at: 0)
        meals.sort { $0.date > $1.date }
        showAddMeal = false
        pendingMealDate = nil
    }

    func addInsulin(_ log: InsulinLog) {
        insulinLogs.insert(log, at: 0)
        insulinLogs.sort { $0.date > $1.date }
    }

    func addWatchMeal(food: String, id: String) {
        guard !handledWatchIDs.contains(id) else { return }
        handledWatchIDs.append(id)
        if handledWatchIDs.count > 40 {
            handledWatchIDs.removeFirst(handledWatchIDs.count - 40)
        }
        let meal = MealLog(
            food: MealFood(rawValue: food) ?? .somethingElse,
            duration: .medium,
            contexts: [.desk],
            drink: .water,
            sugarSpoons: 0,
            feelings: [],
            sleepHours: healthSleepHours ?? 5.5,
            stress: .medium,
            rise: points.recentRise,
            carbsGrams: nil,
            insulinUnits: nil,
            sourceID: id
        )
        meals.insert(meal, at: 0)
    }

    func addCheckIn(_ checkIn: HabitCheckIn) {
        checkIns.insert(checkIn, at: 0)
    }

    func addSession(exercise: ExerciseKind, reps: Int) {
        sessions.insert(CoachSession(date: Date(), exercise: exercise, reps: reps), at: 0)
    }

    func openCoach(_ exercise: ExerciseKind) {
        tab = .habits
        coach = exercise
    }

    func openAddMeal() {
        tab = .meals
        showAddMeal = true
    }

    func growPlan() {
        plan.startMinutes = plan.growMinutes
        plan.growMinutes += 5
    }

    func swapPlan() {
        plan.variant = (plan.variant + 1) % 3
        plan.startMinutes = 5
        plan.growMinutes = 10
    }

    func setReminder(_ slot: ReminderSlot, goal: String) {
        reminder = slot
        notifications.scheduleReminder(slot, title: goal)
    }

    // MARK: - Reset

    func restart() {
        suppressSave = true
        saveGeneration += 1
        saveTask?.cancel()
        repository.clear()
        notifications.clearAll()
        WidgetCenter.shared.reloadAllTimelines()
        stage = .welcome
        tab = .home
        watchLink = .idle
        cgmLink = .idle
        didFinishOnboarding = false
        profile = UserProfile()
        points = []
        meals = []
        insulinLogs = []
        checkIns = []
        sessions = []
        plan = HabitPlan()
        reminder = .off
        gmiHistory = [:]
        stepsToday = 0
        caloriesToday = 0
        healthSleepHours = nil
        coach = nil
        showAddMeal = false
        showInsulin = false
        handledWatchIDs = []
        suppressSave = false
    }

    // MARK: - Saving

    private func observe() {
        cancellable = objectWillChange.sink { [weak self] _ in
            Task { @MainActor in
                self?.scheduleSave()
            }
        }
    }

    private func scheduleSave() {
        guard !suppressSave, !isPreview, didFinishOnboarding else { return }
        saveGeneration += 1
        let token = saveGeneration
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(400))
            } catch {
                return
            }
            guard token == self.saveGeneration else { return }
            self.repository.save(self.persisted())
            self.broadcast()
        }
    }

    private func broadcast() {
        link.push(GlucoseSnapshot(points: day))
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func persisted() -> PersistedState {
        PersistedState(
            didFinishOnboarding: didFinishOnboarding,
            tab: tab,
            watchConnected: watchLink == .connected,
            cgmConnected: cgmLink == .connected,
            meals: meals,
            checkIns: checkIns,
            sessions: sessions,
            plan: plan,
            handledWatchIDs: handledWatchIDs,
            profile: profile,
            insulinLogs: insulinLogs,
            reminder: reminder,
            gmiHistory: gmiHistory
        )
    }

    private func apply(_ saved: PersistedState) {
        didFinishOnboarding = true
        stage = .main
        tab = saved.tab
        watchLink = saved.watchConnected ? .connected : .idle
        cgmLink = saved.cgmConnected ? .connected : .idle
        plan = saved.plan
        handledWatchIDs = saved.handledWatchIDs
        profile = saved.profile
        reminder = saved.reminder
        gmiHistory = saved.gmiHistory
        meals = saved.meals
        insulinLogs = saved.insulinLogs
        checkIns = saved.checkIns
        sessions = saved.sessions
    }
}
