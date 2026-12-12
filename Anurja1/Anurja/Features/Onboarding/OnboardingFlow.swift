import AnurjaKit
import AuthenticationServices
import SwiftUI

/// Onboarding (spec 3, 5.1): a welcome screen, then six steps pushed onto a
/// navigation stack, so Back and the edge swipe work as everywhere in iOS.
struct OnboardingFlow: View {
    enum Step: Hashable {
        case mode, goal, about, schedule, health, guardian, privacy, plan

        /// The "Step N of 6" number; nil where no counter is shown.
        var number: Int? {
            switch self {
            case .mode: 1
            case .goal: 2
            case .about: 3
            case .schedule: 4
            case .health, .guardian: 5
            case .privacy: 6
            case .plan: nil
            }
        }
    }

    @Environment(AppModel.self) private var model
    @State private var path: [Step] = []
    @State private var draft = UserProfile()
    /// Steps where the person has made a choice, for the ones that need one.
    @State private var answered: Set<Step> = []
    @State private var noneApply = false
    @State private var guardianName = ""
    @State private var guardianAgrees = false

    var body: some View {
        NavigationStack(path: $path) {
            WelcomeScreen { path.append(.mode) }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Step.self) { step in
                    page(for: step)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarBackground(.hidden, for: .navigationBar)
                }
        }
        .tint(Color.terracottaText)
    }

    @ViewBuilder
    private func page(for step: Step) -> some View {
        switch step {
        case .mode, .goal, .about, .schedule: profilePage(step)
        case .health, .guardian: healthPage(step)
        case .privacy:
            PrivacyStep { advance(from: .privacy) }
        case .plan:
            PlanReadyStep(profile: $draft) { model.completeOnboarding(draft) }
        }
    }

    /// Who the person is and how they train.
    @ViewBuilder
    private func profilePage(_ step: Step) -> some View {
        switch step {
        case .mode:
            OnboardingPage(
                step: step, title: "How will you use Anurja?", subtitle: "You can change this anytime in your profile.",
                canContinue: answered.contains(.mode), next: advance
            ) {
                ModeStep(mode: $draft.mode) { answered.insert(.mode) }
            }
        case .goal:
            if draft.mode == .athlete {
                OnboardingPage(
                    step: step, title: "Pick your sport",
                    subtitle: "Tap your main sport first. Tap more to add them as extra sports.",
                    canContinue: draft.primarySportID != nil, next: advance
                ) {
                    SportPicker(primary: $draft.primarySportID, secondary: $draft.secondarySportIDs)
                }
            } else {
                OnboardingPage(
                    step: step, title: "What's your main goal?", subtitle: "Pick the one that matters most.",
                    canContinue: answered.contains(.goal), next: advance
                ) {
                    GoalStep(goal: $draft.goal, chosen: answered.contains(.goal)) { answered.insert(.goal) }
                }
            }
        case .about:
            OnboardingPage(
                step: step, title: "About you",
                subtitle: "Used to suggest targets. Stays on your device unless you share it.",
                canContinue: true, next: advance
            ) {
                AboutYouStep(profile: $draft)
            }
        case .schedule:
            OnboardingPage(
                step: step, title: "Experience and schedule", subtitle: "This shapes how your plan starts.",
                canContinue: true, next: advance
            ) {
                ScheduleStep(profile: $draft)
            }
        default:
            EmptyView()
        }
    }

    /// The health questions, and a guardian's consent for under-18s.
    @ViewBuilder
    private func healthPage(_ step: Step) -> some View {
        switch step {
        case .health:
            OnboardingPage(
                step: step, title: "Quick health check",
                subtitle: "Select anything that applies. It never stops you training. We just start you gently.",
                canContinue: noneApply || !draft.questionnaireYes.isEmpty || !draft.conditions.isEmpty,
                next: advance
            ) {
                HealthCheckStep(profile: $draft, noneApply: $noneApply)
            }
        case .guardian:
            OnboardingPage(
                step: step, title: "A parent or guardian needs to agree",
                subtitle: "People under 18 need a parent or guardian's consent before Anurja stores any health data.",
                canContinue: !guardianName.trimmingCharacters(in: .whitespaces).isEmpty && guardianAgrees,
                next: advance
            ) {
                GuardianStep(name: $guardianName, agrees: $guardianAgrees)
            }
        default:
            EmptyView()
        }
    }

    private func advance(from step: Step) {
        switch step {
        case .mode: path.append(.goal)
        case .goal: path.append(.about)
        case .about: path.append(.schedule)
        case .schedule: path.append(.health)
        case .health: path.append(draft.isMinor ? .guardian : .privacy)
        case .guardian:
            draft.parentalConsent = ParentalConsent(
                guardianName: guardianName.trimmingCharacters(in: .whitespaces), date: Date())
            path.append(.privacy)
        case .privacy:
            draft.programID = StarterPlan.program(for: draft).id
            path.append(.plan)
        case .plan: break
        }
    }
}

// MARK: - Page layout

/// One onboarding step: counter, title and subtitle, the content, and the
/// Continue button pinned to the bottom. When Continue is not yet
/// available, a line above it says why.
struct OnboardingPage<Content: View>: View {
    var step: OnboardingFlow.Step
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var canContinue: Bool
    var buttonTitle: LocalizedStringKey = "Continue"
    /// Called with this page's step when Continue is tapped.
    var next: (OnboardingFlow.Step) -> Void
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageTitle(step: step.number, title: title, subtitle: subtitle)
                VStack(alignment: .leading, spacing: 16) { content }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.cream)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if !canContinue {
                    Text("Choose one to continue").font(.subheadline).foregroundStyle(Color.muted)
                }
                PrimaryButton(title: buttonTitle, enabled: canContinue) { next(step) }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .background(Color.cream)
        }
    }
}

struct PageTitle: View {
    var step: Int?
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey?

    var body: some View {
        VStack(spacing: 8) {
            if let step {
                Text("Step \(step) of 6").font(.subheadline).foregroundStyle(Color.muted)
            }
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle).font(.body).foregroundStyle(Color.muted)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }
}
