import AnurjaKit
import CloudKit
import SwiftUI
import UIKit

/// Silent pushes (iCloud changes, a coach's shared athletes) and accepting
/// a coach invitation need UIKit's delegates.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        Task { @MainActor in
            await AppModel.shared.refresh()
            completionHandler(.newData)
        }
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        Task { @MainActor in await AppModel.shared.acceptShare(cloudKitShareMetadata) }
    }
}

@main
struct AnurjaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Color.terracotta)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if model.profile == nil {
                OnboardingFlow().transition(.opacity)
            } else {
                MainView().transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: model.profile == nil)
        .safeAreaInset(edge: .top) {
            if model.services.storageUnavailable {
                Label("Anurja could not open its storage, so nothing you enter now will be kept. Restart your device, and free up space if it is full.", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.maroon.opacity(0.12))
            }
        }
        .task { await model.refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
    }
}

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case today, train, nutrition, trends, more
    case squad, compare, planBuilder, gym

    var id: String { rawValue }

    static let athlete: [AppSection] = [.today, .train, .nutrition, .trends, .more]
    static let coach: [AppSection] = [.squad, .compare, .planBuilder, .gym]

    var title: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .train: "Train"
        case .nutrition: "Nutrition"
        case .trends: "Trends"
        case .more: "More"
        case .squad: "Squad"
        case .compare: "Compare"
        case .planBuilder: "Plan builder"
        case .gym: "Gym control"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max.fill"
        case .train: "figure.strengthtraining.traditional"
        case .nutrition: "fork.knife"
        case .trends: "chart.xyaxis.line"
        case .more: "ellipsis.circle"
        case .squad: "person.3.fill"
        case .compare: "chart.bar.xaxis"
        case .planBuilder: "calendar.badge.plus"
        case .gym: "building.2.fill"
        }
    }

    @MainActor @ViewBuilder
    var screen: some View {
        switch self {
        case .today: TodayView()
        case .train: TrainView()
        case .nutrition: NutritionView()
        case .trends: TrendsView()
        case .more: MoreView()
        case .squad: SquadOverviewView()
        case .compare: CompareAthletesView()
        case .planBuilder: PlanBuilderView()
        case .gym: GymControlView()
        }
    }
}

/// NavigationStack per tab on iPhone; NavigationSplitView with the coach
/// and trainer dashboard on iPad (spec 4.2).
struct MainView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(AppModel.self) private var model
    @State private var tab: AppSection = .today
    @State private var section: AppSection? = .today

    var body: some View {
        Group {
            if sizeClass == .regular {
                NavigationSplitView {
                    List(selection: $section) {
                        Section("You") {
                            ForEach(AppSection.athlete) { item in
                                Label(item.title, systemImage: item.symbol).tag(item)
                            }
                        }
                        Section("Coach and trainer") {
                            ForEach(AppSection.coach) { item in
                                Label(item.title, systemImage: item.symbol).tag(item)
                            }
                        }
                    }
                    .navigationTitle("Anurja")
                } detail: {
                    NavigationStack {
                        (section ?? .today).screen
                    }
                    .id(section)
                }
            } else {
                TabView(selection: $tab) {
                    ForEach(AppSection.athlete) { item in
                        NavigationStack { item.screen }
                            .tabItem { Label(item.title, systemImage: item.symbol) }
                            .tag(item)
                    }
                }
            }
        }
        .fullScreenCover(isPresented: Binding(get: { model.recorder != nil || model.finished != nil }, set: { _ in })) {
            if let finished = model.finished {
                NavigationStack { WorkoutSummaryView(finished: finished) }
            } else if let recorder = model.recorder {
                RecordWorkoutView(recorder: recorder)
            }
        }
    }
}

#if DEBUG
#Preview("Main, iPhone (sample data)") {
    MainView().environment(AppModel.preview())
}

#Preview("Onboarding") {
    RootView().environment(AppModel.preview(onboarded: false))
}
#endif
