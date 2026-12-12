import AnurjaKit
import CloudKit
import SwiftUI
import UIKit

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
                Label(
                    """
                    Anurja could not open its storage, so nothing you enter now will be kept. Restart your device, \
                    and free up space if it is full.
                    """,
                    systemImage: "exclamationmark.triangle"
                )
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
    case today, train, nutrition, trends, profile
    case squad, compare, planBuilder, gym

    var id: String { rawValue }

    /// The iPhone tabs. Profile opens from the avatar on Today.
    static let tabs: [AppSection] = [.today, .train, .nutrition, .trends]
    /// The iPad sidebar's own section.
    static let athlete: [AppSection] = [.today, .train, .nutrition, .trends, .profile]
    static let coach: [AppSection] = [.squad, .compare, .planBuilder, .gym]

    var title: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .train: "Train"
        case .nutrition: "Nutrition"
        case .trends: "Trends"
        case .profile: "Profile"
        case .squad: "Squad"
        case .compare: "Compare"
        case .planBuilder: "Plan builder"
        case .gym: "Gym control"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .train: "dumbbell"
        case .nutrition: "fork.knife"
        case .trends: "chart.xyaxis.line"
        case .profile: "person.crop.circle"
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
        case .profile: ProfileView()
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
                    ForEach(AppSection.tabs) { item in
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
