import AnurjaKit
import AuthenticationServices
import SwiftUI

// MARK: - Plan ready

struct PlanReadyStep: View {
    @Binding var profile: UserProfile
    var start: () -> Void
    @State private var changing = false

    var body: some View {
        let program = profile.program ?? StarterPlan.program(for: profile)
        ScrollView {
            VStack(spacing: 20) {
                PageTitle(
                    step: nil, title: "Your plan is ready",
                    subtitle: "Built from your answers. Change it anytime in Train.")
                PlanCard(program: program, minutes: profile.minutesPerSession)
                if let first = program.sessions.first {
                    CardRows {
                        CardRow { Text("First workout: \(first.name)").font(.headline) }
                        ForEach(first.items) { item in
                            RowDivider()
                            CardRow {
                                Text(verbatim: item.exercise?.name ?? item.exerciseID).foregroundStyle(Color.ink)
                                Spacer()
                                Text(verbatim: "\(item.sets) × \(item.reps)").foregroundStyle(Color.muted)
                                    .monospacedDigit()
                            }
                        }
                    }
                }
                if profile.needsCaution { CautionNote() }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Every week, aim for").font(.headline)
                    Text("150 to 300 minutes of activity and 2 strength days.").font(.subheadline).foregroundStyle(
                        Color.muted)
                }
                .anurjaCard()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(Color.cream)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                PrimaryButton(title: "Start Training", action: start)
                Button("Choose a Different Plan") { changing = true }
                    .font(.headline)
                    .foregroundStyle(Color.terracottaText)
                    .frame(minHeight: 44)
                DisclaimerText()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .background(Color.cream)
        }
        .sheet(isPresented: $changing) {
            NavigationStack {
                ProgramChooser(
                    selection: Binding(get: { profile.programID ?? program.id }, set: { profile.programID = $0 }))
            }
        }
    }
}

/// The program name, how often and how long, and which weekdays.
struct PlanCard: View {
    var program: ProgramTemplate
    var minutes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: program.name).font(.title2.bold()).foregroundStyle(Color.ink)
                Text("\(program.daysPerWeek) days a week · \(program.weeks) weeks · about \(minutes) min")
                    .font(.subheadline).foregroundStyle(Color.muted)
            }
            WeekdayDots(trainingDays: Schedule.trainingWeekdays(program.daysPerWeek))
        }
        .anurjaCard(padding: 20)
    }
}

/// Seven circles, Monday to Sunday in the person's locale, filled on
/// training days.
struct WeekdayDots: View {
    var trainingDays: [Int]

    var body: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let names = calendar.standaloneWeekdaySymbols
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        HStack(spacing: 8) {
            ForEach(order, id: \.self) { weekday in
                let isTraining = trainingDays.contains(weekday)
                Text(verbatim: symbols[weekday - 1])
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isTraining ? Color.white : Color.muted)
                    .frame(maxWidth: 44)
                    .aspectRatio(1, contentMode: .fit)
                    .background(isTraining ? Color.terracotta : Color(uiColor: .tertiarySystemFill), in: Circle())
                    .accessibilityLabel(Text(verbatim: names[weekday - 1]))
                    .accessibilityValue(isTraining ? Text("Training day") : Text("Rest day"))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Pick a different program from the library.
struct ProgramChooser: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: String

    var body: some View {
        List(ProgramLibrary.all) { program in
            Button {
                selection = program.id
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: program.name).font(.headline).foregroundStyle(Color.ink)
                        Text("\(program.daysPerWeek) days a week · \(program.weeks) weeks").font(.subheadline)
                            .foregroundStyle(Color.muted)
                        Text(verbatim: program.summary).font(.footnote).foregroundStyle(Color.muted)
                    }
                    Spacer()
                    if program.id == selection {
                        Image(systemName: "checkmark").font(.headline).foregroundStyle(Color.terracottaText)
                    }
                }
            }
            .accessibilityAddTraits(program.id == selection ? .isSelected : [])
        }
        .navigationTitle("Choose a Plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
    }
}

#if DEBUG
#Preview("Onboarding flow") {
    OnboardingFlow().environment(AppModel.preview(onboarded: false))
}

#Preview("Health check") {
    ScrollView {
        VStack {
            HealthCheckStep(
                profile: .constant(UserProfile(questionnaireYes: [.chestPain])), noneApply: .constant(false))
        }.padding()
    }
    .background(Color.cream)
}
#endif
