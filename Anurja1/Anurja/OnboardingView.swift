import AnurjaKit
import SwiftUI

/// Goal-based onboarding for Everyday Fitness Mode and the Athlete Mode
/// sport pick (spec 3, 5.1).
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, mode, goal, about, schedule, health, guardian, privacy, plan
    }

    @Environment(AppModel.self) private var model
    @State private var step: Step = .welcome
    @State private var draft = UserProfile()
    @State private var guardianName = ""
    @State private var guardianAgrees = false
    @State private var agreesToStorage = false

    var body: some View {
        Group {
            if step == .welcome {
                WelcomeStep { step = .mode }
            } else {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            content
                        }
                        .padding(20)
                        .frame(maxWidth: 640)
                        .frame(maxWidth: .infinity)
                    }
                    .background(CreamBackground())
                    .safeAreaInset(edge: .bottom) {
                        PrimaryButton(title: step == .plan ? "Start training" : "Next", symbol: step == .plan ? "checkmark" : "arrow.right", enabled: canContinue) {
                            advance()
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .frame(maxWidth: 640)
                        .frame(maxWidth: .infinity)
                        .background(Color.cream)
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Back") { goBack() }
                        }
                    }
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome:
            EmptyView()
        case .mode:
            ScreenHeader(title: "How will you use Anurja?", subtitle: "You can switch at any time in More.")
            OptionRow(symbol: "heart.fill", title: "Everyday Fitness", subtitle: "Get fitter, stronger or healthier with a plan built around your goal.", selected: draft.mode == .everyday) {
                draft.mode = .everyday
            }
            OptionRow(symbol: "trophy.fill", title: "Athlete", subtitle: "Train for your sport with its events, workload and recovery rules.", selected: draft.mode == .athlete) {
                draft.mode = .athlete
            }
        case .goal:
            if draft.mode == .athlete {
                SportPicker(primary: $draft.primarySportID, secondary: $draft.secondarySportIDs)
            } else {
                ScreenHeader(title: "What is your main goal?", subtitle: nil)
                ForEach(FitnessGoal.allCases) { goal in
                    OptionRow(symbol: goal.symbol, label: goal.label, selected: draft.goal == goal) {
                        draft.goal = goal
                    }
                }
            }
        case .about:
            AboutYouStep(profile: $draft)
        case .schedule:
            ScheduleStep(profile: $draft)
        case .health:
            HealthCheckStep(profile: $draft)
        case .guardian:
            ScreenHeader(title: "A parent or guardian needs to agree", subtitle: "Anurja users under 18 need a parent or guardian's consent before any health data is stored or shared.")
            VStack(alignment: .leading, spacing: 12) {
                TextField("Parent or guardian's full name", text: $guardianName)
                    .textContentType(.name)
                    .padding(12)
                    .background(Color.cream, in: RoundedRectangle(cornerRadius: 12))
                Toggle("I am this person's parent or guardian and I agree to Anurja storing their training and health data as described on the next screen.", isOn: $guardianAgrees)
                    .scaledFont(size: 15)
            }
            .anurjaCard()
        case .privacy:
            PrivacyConsentStep(agrees: $agreesToStorage)
        case .plan:
            StarterPlanStep(profile: draft)
        }
    }

    private var canContinue: Bool {
        switch step {
        case .goal: draft.mode == .everyday || draft.primarySportID != nil
        case .guardian: !guardianName.trimmingCharacters(in: .whitespaces).isEmpty && guardianAgrees
        case .privacy: agreesToStorage
        default: true
        }
    }

    private func advance() {
        switch step {
        case .health:
            step = draft.isMinor ? .guardian : .privacy
        case .guardian:
            draft.parentalConsent = ParentalConsent(guardianName: guardianName, date: Date())
            step = .privacy
        case .plan:
            model.completeOnboarding(draft)
        default:
            step = Step(rawValue: step.rawValue + 1) ?? .plan
        }
    }

    private func goBack() {
        switch step {
        case .privacy:
            step = draft.isMinor ? .guardian : .health
        default:
            step = Step(rawValue: step.rawValue - 1) ?? .welcome
        }
    }
}

private struct WelcomeStep: View {
    var begin: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            SunburstMark()
                .frame(width: 140, height: 140)
                .padding(18)
                .background(Color.cream.opacity(0.9), in: Circle())
            Text("Anurja")
                .scaledFont(size: 44, weight: .bold, design: .serif, relativeTo: .largeTitle)
                .foregroundStyle(.white)
            Text("Train, track and recover, for every sport and every body.")
                .scaledFont(size: 18)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Spacer()
            PrimaryButton(title: "Begin your journey", action: begin)
                .frame(maxWidth: 520)
        }
        .padding(24)
        .background(WarmBackground())
    }
}

struct SportPicker: View {
    @Binding var primary: String?
    @Binding var secondary: [String]

    var body: some View {
        ScreenHeader(title: "Pick your sport", subtitle: "Tap once for your main sport. Tap others to add them as secondary sports.")
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
            ForEach(SportLibrary.all) { sport in
                let isPrimary = primary == sport.id
                let isSecondary = secondary.contains(sport.id)
                Button {
                    toggle(sport.id)
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: sport.symbol)
                            .font(.title2)
                            .accessibilityHidden(true)
                        Text(sport.name)
                            .scaledFont(size: 15, weight: .semibold)
                            .multilineTextAlignment(.center)
                        if isPrimary {
                            Text("Main sport").scaledFont(size: 12)
                        } else if isSecondary {
                            Text("Secondary").scaledFont(size: 12)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 96)
                    .padding(8)
                    .foregroundStyle(isPrimary ? Color.white : Color.ink)
                    .background(isPrimary ? Color.terracotta : (isSecondary ? Color.blush : Color.card), in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.sand))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isPrimary || isSecondary ? .isSelected : [])
            }
        }
    }

    private func toggle(_ id: String) {
        if primary == id {
            primary = secondary.first
            secondary.removeAll { $0 == primary }
        } else if primary == nil {
            primary = id
        } else if secondary.contains(id) {
            secondary.removeAll { $0 == id }
        } else {
            secondary.append(id)
        }
    }
}

struct AboutYouStep: View {
    @Binding var profile: UserProfile
    private let currentYear = Calendar.current.component(.year, from: Date())

    var body: some View {
        ScreenHeader(title: "Tell us about you", subtitle: "Used to suggest targets. Everything stays on your device unless you choose to share it.")
        VStack(alignment: .leading, spacing: 14) {
            TextField("Name", text: $profile.name)
                .textContentType(.givenName)
                .padding(12)
                .background(Color.cream, in: RoundedRectangle(cornerRadius: 12))
            Picker("Year of birth", selection: Binding(get: { profile.birthYear ?? 0 }, set: { profile.birthYear = $0 == 0 ? nil : $0 })) {
                Text("Not set").tag(0)
                ForEach((currentYear - 90...currentYear - 8).reversed(), id: \.self) { year in
                    Text(String(year)).tag(year)
                }
            }
            Picker("Sex", selection: $profile.sex) {
                ForEach(Sex.allCases) { Text($0.label).tag($0) }
            }
            MeasurementField(title: "Height (cm)", value: $profile.heightCm, range: 100...230)
            MeasurementField(title: "Weight (kg)", value: $profile.weightKg, range: 25...250)
        }
        .anurjaCard()
    }
}

struct MeasurementField: View {
    var title: LocalizedStringKey
    @Binding var value: Double?
    var range: ClosedRange<Double>

    var body: some View {
        LabeledContent(title) {
            TextField(title, value: Binding(get: { value }, set: { value = $0.map { min(max($0, range.lowerBound), range.upperBound) } }), format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 120)
        }
    }
}

struct ScheduleStep: View {
    @Binding var profile: UserProfile

    var body: some View {
        ScreenHeader(title: "Your experience and schedule", subtitle: nil)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Experience.allCases) { level in
                Chip(title: level.label, selected: profile.experience == level) { profile.experience = level }
            }
        }
        .anurjaCard()
        VStack(alignment: .leading, spacing: 8) {
            Stepper(value: $profile.daysPerWeek, in: 1...7) {
                Text("\(profile.daysPerWeek) days a week")
            }
            Stepper(value: $profile.minutesPerSession, in: 15...120, step: 15) {
                Text("\(profile.minutesPerSession) minutes a session")
            }
        }
        .anurjaCard()
        VStack(alignment: .leading, spacing: 10) {
            Text("Where will you train?").scaledFont(size: 17, weight: .semibold)
            ForEach(TrainingLocation.allCases) { place in
                Chip(title: place.label, selected: profile.location == place) { profile.location = place }
            }
        }
        .anurjaCard()
    }
}

struct HealthCheckStep: View {
    @Binding var profile: UserProfile

    var body: some View {
        ScreenHeader(title: "A quick health check", subtitle: "A yes doesn't stop you training. It means Anurja suggests checking with a doctor first and starts you gently.")
        VStack(alignment: .leading, spacing: 14) {
            ForEach(ReadinessQuestion.allCases) { question in
                Toggle(question.question, isOn: Binding(get: { profile.questionnaireYes.contains(question) }, set: { yes in
                    if yes { profile.questionnaireYes.insert(question) } else { profile.questionnaireYes.remove(question) }
                }))
                .scaledFont(size: 15)
            }
        }
        .anurjaCard()
        VStack(alignment: .leading, spacing: 10) {
            Text("Do any of these apply to you?").scaledFont(size: 17, weight: .semibold)
            FlowLayout {
                ForEach(HealthCondition.allCases) { condition in
                    Chip(title: condition.label, selected: profile.conditions.contains(condition)) {
                        if profile.conditions.contains(condition) { profile.conditions.remove(condition) } else { profile.conditions.insert(condition) }
                    }
                }
            }
            TextField("Any injuries we should know about?", text: $profile.injuries, axis: .vertical)
                .padding(12)
                .background(Color.cream, in: RoundedRectangle(cornerRadius: 12))
        }
        .anurjaCard()
        if profile.needsCaution {
            CautionNote()
        }
        DisclaimerText()
    }
}

struct CautionNote: View {
    var body: some View {
        Label {
            Text("Please talk to a doctor before you start. Your plan starts gently, and you can stop or slow down at any time.")
                .scaledFont(size: 15)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "stethoscope")
        }
        .foregroundStyle(Color.maroon)
        .anurjaCard()
    }
}

struct PrivacyConsentStep: View {
    @Binding var agrees: Bool

    var body: some View {
        ScreenHeader(title: "Your data, your choice", subtitle: nil)
        VStack(alignment: .leading, spacing: 12) {
            PrivacyPoint(symbol: "iphone", text: "Your workouts, vitals and meals are stored on your device, and in your own iCloud if you turn syncing on.")
            PrivacyPoint(symbol: "person.2", text: "Nothing is shared with a coach, trainer or anyone else unless you turn it on, per data type. You can stop at any time.")
            PrivacyPoint(symbol: "video.slash", text: "Camera rep counting runs on your device. No video is saved unless you agree to it separately.")
            PrivacyPoint(symbol: "trash", text: "You can export or delete all of your data from More at any time.")
            Toggle("I agree to Anurja storing my training and health data as described.", isOn: $agrees)
                .scaledFont(size: 15, weight: .semibold)
                .padding(.top, 6)
        }
        .anurjaCard()
    }
}

struct PrivacyPoint: View {
    var symbol: String
    var text: LocalizedStringKey

    var body: some View {
        Label {
            Text(text).scaledFont(size: 15).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color.forest)
        }
    }
}

struct StarterPlanStep: View {
    var profile: UserProfile

    var body: some View {
        let program = StarterPlan.program(for: profile)
        ScreenHeader(title: "Your starter plan", subtitle: "Built from your answers. You can change it in Train.")
        VStack(alignment: .leading, spacing: 8) {
            Text(program.name).scaledFont(size: 22, weight: .bold)
            Text(program.summary).scaledFont(size: 15).foregroundStyle(Color.muted)
            Text("\(program.daysPerWeek) days a week · \(program.weeks) weeks").scaledFont(size: 14, weight: .semibold)
            Text(program.progression).scaledFont(size: 14).foregroundStyle(Color.muted)
        }
        .anurjaCard()
        if profile.needsCaution { CautionNote() }
        VStack(alignment: .leading, spacing: 6) {
            Text("Every week you'll aim for").scaledFont(size: 15, weight: .semibold)
            Text("150 to 300 minutes of activity and 2 strength days. General guidance, not a medical prescription.")
                .scaledFont(size: 14)
                .foregroundStyle(Color.muted)
        }
        .anurjaCard()
    }
}

#if DEBUG
#Preview("Onboarding flow") {
    OnboardingFlow().environment(AppModel.preview(onboarded: false))
}

#Preview("Health check") {
    ScrollView { HealthCheckStep(profile: .constant(UserProfile(questionnaireYes: [.chestPain]))) }.padding()
}
#endif
