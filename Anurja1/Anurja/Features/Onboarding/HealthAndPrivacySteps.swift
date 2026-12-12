import AnurjaKit
import AuthenticationServices
import SwiftUI

// MARK: - Step 4: experience and schedule

struct ScheduleStep: View {
    @Binding var profile: UserProfile

    var body: some View {
        SectionCaption(text: "Experience")
        CardRows {
            ForEach(Array(Experience.allCases.enumerated()), id: \.element) { index, level in
                if index > 0 { RowDivider() }
                ChoiceRow(level.label, selected: profile.experience == level) { profile.experience = level }
            }
        }
        SectionCaption(text: "Schedule")
        CardRows {
            CardRow {
                Text("Days a week").foregroundStyle(Color.ink).layoutPriority(1)
                Picker("Days a week", selection: $profile.daysPerWeek) {
                    ForEach(1...7, id: \.self) { Text(verbatim: "\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
            }
            RowDivider()
            CardRow {
                Text("Minutes a session").foregroundStyle(Color.ink)
                Spacer()
                Menu {
                    Picker("Minutes a session", selection: $profile.minutesPerSession) {
                        ForEach(Array(stride(from: 15, through: 120, by: 15)), id: \.self) { Text("\($0) min").tag($0) }
                    }
                } label: {
                    MenuValue(text: String(localized: "\(profile.minutesPerSession) min"), placeholder: false)
                }
            }
        }
        SectionCaption(text: "Where you train")
        CardRows {
            ForEach(Array(TrainingLocation.allCases.enumerated()), id: \.element) { index, place in
                if index > 0 { RowDivider() }
                ChoiceRow(place.label, selected: profile.location == place) { profile.location = place }
            }
        }
    }
}

// MARK: - Step 5: health check

struct HealthCheckStep: View {
    @Binding var profile: UserProfile
    @Binding var noneApply: Bool

    var body: some View {
        CardRows {
            ChoiceRow(selected: noneApply) {
                noneApply = true
                profile.questionnaireYes = []
                profile.conditions = []
            } label: {
                Text("None of these apply to me").font(.headline)
            }
        }
        CardRows {
            ForEach(Array(ReadinessQuestion.allCases.enumerated()), id: \.element) { index, question in
                if index > 0 { RowDivider() }
                ChoiceRow(question.shortLabel, kind: .checkbox, selected: profile.questionnaireYes.contains(question)) {
                    toggle(question, in: &profile.questionnaireYes)
                }
                .accessibilityHint(Text(verbatim: question.question))
            }
            RowDivider()
            ForEach(Array([HealthCondition.diabetes, .pregnancy].enumerated()), id: \.element) { index, condition in
                if index > 0 { RowDivider() }
                ChoiceRow(condition.label, kind: .checkbox, selected: profile.conditions.contains(condition)) {
                    toggle(condition, in: &profile.conditions)
                }
            }
        }
        if profile.needsCaution && !noneApply {
            CautionNote()
        }
        SectionCaption(text: "Injuries (optional)")
        TextField("For example, a sore left knee", text: $profile.injuries, axis: .vertical)
            .padding(16)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        DisclaimerText()
    }

    private func toggle<T: Hashable>(_ item: T, in set: inout Set<T>) {
        if set.contains(item) { set.remove(item) } else { set.insert(item) }
        if !set.isEmpty { noneApply = false }
    }
}

struct CautionNote: View {
    var body: some View {
        Label {
            Text(
                """
                Please talk to a doctor before you start. Your plan starts gently, and you can stop or slow down at \
                any time.
                """
            )
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "stethoscope")
        }
        .foregroundStyle(Color.maroon)
        .anurjaCard()
    }
}

// MARK: - Guardian (under 18 only)

struct GuardianStep: View {
    @Binding var name: String
    @Binding var agrees: Bool

    var body: some View {
        CardRows {
            CardRow {
                TextField("Parent or guardian's full name", text: $name)
                    .textContentType(.name)
            }
        }
        CardRows {
            ChoiceRow(kind: .checkbox, selected: agrees) {
                agrees.toggle()
            } label: {
                Text(
                    """
                    I am their parent or guardian, and I agree to Anurja storing their training and health data as \
                    described on the next screen.
                    """
                )
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Step 6: privacy

struct PrivacyStep: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    var next: () -> Void
    @State private var showingPolicy = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageTitle(
                    step: 6, title: "Your data, your choice", subtitle: "Private by default. You stay in control.")
                CardRows {
                    point("On your device", "Stored here, and in your iCloud if you sync.")
                    RowDivider()
                    point("You decide who sees it", "Nothing is shared without your say-so.")
                    RowDivider()
                    point("Camera stays private", "Rep counting runs on your device. No video is ever saved.")
                    RowDivider()
                    point("Export or delete anytime", "From your profile.")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(Color.cream)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 14) {
                SignInWithAppleButton(.continue) { request in
                    request.requestedScopes = [.fullName]
                } onCompletion: { result in
                    guard case .success(let authorization) = result,
                        let credential = authorization.credential as? ASAuthorizationAppleIDCredential
                    else { return }
                    let name = credential.fullName.map {
                        PersonNameComponentsFormatter.localizedString(from: $0, style: .default)
                    }.flatMap { $0.isEmpty ? nil : $0 }
                    model.services.sync.signedIn(userID: credential.user, name: name)
                    Task { await model.services.sync.setSyncEnabled(true) }
                    next()
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 54)
                .clipShape(Capsule())
                Button("Skip for now", action: next)
                    .font(.headline)
                    .foregroundStyle(Color.terracottaText)
                    .frame(minHeight: 44)
                Button {
                    showingPolicy = true
                } label: {
                    Text("By continuing you agree to the \(Text("Privacy Policy").underline()).")
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .background(Color.cream)
        }
        .sheet(isPresented: $showingPolicy) {
            NavigationStack {
                PrivacyPolicyView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { showingPolicy = false } }
                    }
            }
        }
    }

    private func point(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline).foregroundStyle(Color.ink)
            Text(detail).font(.subheadline).foregroundStyle(Color.muted)
        }
        .padding(.trailing, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// What Anurja does with data, in plain words. Shown from onboarding and
/// from the profile.
struct PrivacyPolicyView: View {
    var body: some View {
        List {
            Section {
                Text(
                    """
                    Anurja has no server and no advertising, and it does not track you. The Anurja team cannot see \
                    your data.
                    """
                )
            }
            Section("What is stored") {
                PrivacyPoint(
                    symbol: "iphone", text: "Your profile, workouts, meals and water are stored on this device.")
                PrivacyPoint(
                    symbol: "icloud",
                    text:
                        """
                        If you continue with Apple, they are also kept in your own private iCloud, so they appear \
                        on your other devices.
                        """
                )
                PrivacyPoint(
                    symbol: "heart.text.square",
                    text:
                        """
                        Health data is read from Apple Health only after you allow it, and is never used for \
                        advertising.
                        """
                )
                PrivacyPoint(symbol: "video.slash", text: "Camera video is processed on your device and never saved.")
            }
            Section("Who can see it") {
                PrivacyPoint(
                    symbol: "person.2",
                    text:
                        """
                        Only you, and any coach or trainer you choose to share with. You choose what each one sees \
                        and can stop at any time.
                        """
                )
            }
            Section("Your control") {
                PrivacyPoint(
                    symbol: "square.and.arrow.up",
                    text: "Export or delete everything from Profile, then Privacy and Your Data.")
                PrivacyPoint(
                    symbol: "person.badge.shield.checkmark",
                    text: "People under 18 need a parent or guardian's consent.")
            }
        }
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacyPoint: View {
    var symbol: String
    var text: LocalizedStringKey

    var body: some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color.terracottaText)
        }
    }
}
