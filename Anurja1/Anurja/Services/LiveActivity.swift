import ActivityKit
import AnurjaKit
import WidgetKit

/// Shows the workout in progress as a Live Activity (spec 4.1).
@MainActor
final class ActivityKitWorkoutActivity: WorkoutLiveActivity {
    private var activity: Activity<WorkoutActivityAttributes>?

    func start(title: String, detail: String, startDate: Date) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let content = ActivityContent(state: WorkoutActivityAttributes.ContentState(detail: detail), staleDate: nil)
        // A Live Activity is a convenience: if the system refuses one, the workout carries on without it.
        activity = try? Activity.request(
            attributes: WorkoutActivityAttributes(title: title, startDate: startDate), content: content, pushType: nil)
    }

    func update(detail: String) {
        guard let activity else { return }
        let content = ActivityContent(state: WorkoutActivityAttributes.ContentState(detail: detail), staleDate: nil)
        Task { await activity.update(content) }
    }

    func end() {
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}

func reloadWidgets() {
    WidgetCenter.shared.reloadAllTimelines()
}
