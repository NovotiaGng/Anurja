import AnurjaKit
import AppIntents

struct LogWaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Log water"
    static let description = IntentDescription("Adds a glass of water to today's total.")

    @Parameter(title: "Millilitres", default: 250, inclusiveRange: (50, 2000))
    var millilitres: Int

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.shared
        guard model.profile != nil else {
            return .result(dialog: "Open Anurja to set up your profile first.")
        }
        model.logWater(millilitres)
        let total = model.waterMillilitres(on: Date())
        return .result(dialog: "Logged \(millilitres) ml. You've had \(total) ml today.")
    }
}

struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Start today's workout"
    static let description = IntentDescription("Opens Anurja and starts today's planned session.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.shared
        guard let session = model.todaySession() else {
            return .result(dialog: "There's no session planned for today.")
        }
        if model.recorder == nil { model.start(WorkoutPlan(session: session)) }
        return .result(dialog: "Starting \(session.name).")
    }
}

struct LogSetIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a set"
    static let description = IntentDescription("Logs a set of the current exercise in the workout you're doing.")

    @Parameter(title: "Reps", inclusiveRange: (1, 200))
    var reps: Int

    @Parameter(title: "Weight (kg)")
    var weight: Double?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.shared
        guard let recorder = model.recorder, let item = recorder.currentPrescription, let exercise = item.exercise
        else {
            return .result(dialog: "Start a workout with exercises in Anurja first.")
        }
        recorder.logSet(LoggedSet(exerciseID: exercise.id, reps: reps, loadKg: weight))
        model.updateLiveActivity()
        return .result(dialog: "Logged \(reps) reps of \(exercise.name).")
    }
}

struct RunHomeSceneIntent: AppIntent {
    static let title: LocalizedStringResource = "Run a training scene"
    static let description = IntentDescription("Runs one of your Anurja Home scenes, like Recovery Night.")

    @Parameter(title: "Scene name")
    var sceneName: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.shared
        await model.refresh()
        for place in model.places {
            if let scene = place.scenes.first(where: {
                $0.name.localizedCaseInsensitiveCompare(sceneName) == .orderedSame
            }) {
                await model.run(scene, in: place)
                if let error = model.lastHomeError {
                    return .result(dialog: "\(error)")
                }
                return .result(dialog: "Running \(scene.name).")
            }
        }
        return .result(dialog: "I couldn't find a scene called \(sceneName).")
    }
}

struct AnurjaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogWaterIntent(), phrases: ["Log water in \(.applicationName)", "Add water to \(.applicationName)"],
            shortTitle: "Log water", systemImageName: "drop.fill")
        AppShortcut(
            intent: StartWorkoutIntent(),
            phrases: ["Start my workout in \(.applicationName)", "Start training with \(.applicationName)"],
            shortTitle: "Start workout", systemImageName: "figure.strengthtraining.traditional")
        AppShortcut(
            intent: LogSetIntent(), phrases: ["Log a set in \(.applicationName)"],
            shortTitle: "Log a set", systemImageName: "checkmark.circle")
        AppShortcut(
            intent: RunHomeSceneIntent(), phrases: ["Run a training scene in \(.applicationName)"],
            shortTitle: "Run a scene", systemImageName: "house")
    }
}
