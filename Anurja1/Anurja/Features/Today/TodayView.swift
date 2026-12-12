import AnurjaKit
import SwiftUI

/// What to do today, how ready you are, and this week's progress.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var showingProfile = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TabHeader(caption: Text(Date(), format: .dateTime.weekday(.wide).day().month(.wide)), title: "Today") {
                    Button {
                        showingProfile = true
                    } label: {
                        InitialAvatar(name: model.profile?.name ?? "")
                    }
                    .accessibilityLabel(Text("Profile"))
                }
                UpNextCard()
                ReadinessCard(snapshot: model.readiness)
                WeeklyGoalsCard(goals: model.weeklyGoals())
                QuickLogRow()
                if let room = model.places.flatMap(\.rooms).first(where: { $0.conditions != nil }),
                    let conditions = room.conditions {
                    ConditionsCard(room: room.name, conditions: conditions)
                }
                DisclaimerText()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color.cream)
        .navigationTitle("Today")
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await model.refresh() }
        .sheet(isPresented: $showingProfile) {
            NavigationStack { ProfileView(presentedAsSheet: true) }
        }
    }
}

/// The next planned session, with one button to start it.
struct UpNextCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let next = model.nextSession(), Calendar.current.isDateInToday(next.date) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Up next").font(.footnote.weight(.semibold)).textCase(.uppercase).foregroundStyle(Color.muted)
                    Text(verbatim: next.session.name).font(.title2.bold()).foregroundStyle(Color.ink)
                    Text("\(model.profile?.minutesPerSession ?? 45) min · \(next.session.items.count) exercises")
                        .font(.subheadline).foregroundStyle(Color.muted)
                }
                if model.readiness?.band == .red {
                    Label(
                        "Your readiness is low today. A lighter session or mobility work may suit you better.",
                        systemImage: "exclamationmark.circle"
                    )
                    .font(.subheadline).foregroundStyle(Color.maroon)
                }
                PrimaryButton(title: "Start Workout") { model.start(WorkoutPlan(session: next.session)) }
            } else if let next = model.nextSession() {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Rest day").font(.footnote.weight(.semibold)).textCase(.uppercase).foregroundStyle(Color.muted)
                    Text("Next: \(next.session.name)").font(.title2.bold()).foregroundStyle(Color.ink)
                    Text(next.date, format: .dateTime.weekday(.wide)).font(.subheadline).foregroundStyle(Color.muted)
                }
                NavigationLink {
                    StartWorkoutView()
                } label: {
                    OutlineLabel(title: "Log a Different Workout")
                }
                .buttonStyle(.plain)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("No plan yet").font(.title2.bold()).foregroundStyle(Color.ink)
                    Text("Pick a plan and Anurja lays out your week.").font(.subheadline).foregroundStyle(Color.muted)
                }
                NavigationLink {
                    ProgramLibraryView()
                } label: {
                    OutlineLabel(title: "Choose a Plan")
                }
                .buttonStyle(.plain)
            }
        }
        .anurjaCard(padding: 20)
    }
}

/// The look of `OutlineButton`, for navigation links.
struct OutlineLabel: View {
    var title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(Color.terracottaText)
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay(Capsule().stroke(Color.terracottaText, lineWidth: 1.5))
            .contentShape(Capsule())
    }
}

/// Plain-language readiness with what drove it (spec 7.1).
struct ReadinessCard: View {
    @Environment(AppModel.self) private var model
    var snapshot: ReadinessSnapshot?
    @State private var connecting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let snapshot {
                Text("Readiness").font(.headline).foregroundStyle(Color.ink)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(snapshot.score)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(snapshot.band.color)
                    VStack(alignment: .leading) {
                        Label(snapshot.band.label, systemImage: snapshot.band.symbol)
                            .font(.headline)
                            .foregroundStyle(snapshot.band.color)
                        Text(snapshot.band.advice).font(.subheadline).foregroundStyle(Color.ink)
                    }
                }
                .accessibilityElement(children: .combine)
                if snapshot.coachOverride != nil {
                    Text("Your coach set today's status.").font(.footnote).foregroundStyle(Color.muted)
                }
                ForEach(snapshot.drivers) { driver in
                    HStack(alignment: .top) {
                        Image(systemName: driver.impact >= 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                            .foregroundStyle(driver.impact >= 0 ? Color.forest : Color.alert)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text(verbatim: driver.input.label).font(.subheadline.weight(.semibold))
                            Text(verbatim: driver.detail).font(.footnote).foregroundStyle(Color.muted)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                if !snapshot.missingInputs.isEmpty {
                    Text("Not included today: \(snapshot.missingInputs.map(\.label).formatted(.list(type: .and)))")
                        .font(.footnote).foregroundStyle(Color.muted)
                }
                if !snapshot.lowQualityInputs.isEmpty {
                    Text(
                        """
                        Counted at half weight because the data is patchy or still building up: \
                        \(snapshot.lowQualityInputs.map(\.label).formatted(.list(type: .and)))
                        """
                    )
                    .font(.footnote).foregroundStyle(Color.muted)
                }
            } else {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Readiness").font(.headline).foregroundStyle(Color.ink)
                        Text(
                            canConnect
                                ? "Needs sleep and heart data."
                                : "Builds up after a few nights of sleep and heart data."
                        )
                        .font(.subheadline).foregroundStyle(Color.muted)
                    }
                    Spacer(minLength: 8)
                    if canConnect {
                        OutlineButton(title: "Connect Health") {
                            Task {
                                connecting = true
                                if await model.services.devices.connect(.healthKit) { await model.refresh() }
                                connecting = false
                            }
                        }
                        .disabled(connecting)
                        .fixedSize()
                    }
                }
            }
        }
        .anurjaCard(padding: 20)
    }

    private var canConnect: Bool { model.services.devices.isAvailable(.healthKit) }
}

struct WeeklyGoalsCard: View {
    var goals: WeeklyGoals

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("This week").font(.headline).foregroundStyle(Color.ink)
            HStack(alignment: .top) {
                RingStat(
                    value: Double(goals.activeMinutes), total: Double(WeeklyGoals.activeMinutesTarget.lowerBound),
                    label: String(localized: "\(goals.activeMinutes) active min"),
                    detail: String(localized: "of \(WeeklyGoals.activeMinutesTarget.lowerBound) min"))
                RingStat(
                    value: Double(goals.strengthDays), total: Double(WeeklyGoals.strengthDaysTarget),
                    label: String(localized: "\(goals.strengthDays) strength days"),
                    detail: String(localized: "of \(WeeklyGoals.strengthDaysTarget) days"))
            }
        }
        .anurjaCard(padding: 20)
    }
}

/// One-tap logging for water, a meal and body weight.
struct QuickLogRow: View {
    @Environment(AppModel.self) private var model
    @State private var addingMeal = false
    @State private var loggingWeight = false
    @State private var waterAdded = 0

    var body: some View {
        HStack(spacing: 12) {
            OutlineButton(title: waterAdded > 0 ? "Added" : "+250 ml", minHeight: 50) {
                model.logWater(250)
                waterAdded += 1
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    waterAdded = 0
                }
            }
            .sensoryFeedback(.success, trigger: waterAdded) { _, new in new > 0 }
            .accessibilityLabel(Text("Log 250 millilitres of water"))
            OutlineButton(title: "Meal", minHeight: 50) { addingMeal = true }
                .accessibilityLabel(Text("Log a meal"))
            OutlineButton(title: "Weight", minHeight: 50) { loggingWeight = true }
                .accessibilityLabel(Text("Log your weight"))
        }
        .sheet(isPresented: $addingMeal) {
            NavigationStack { FoodSearchView(slot: .now) }
        }
        .sheet(isPresented: $loggingWeight) {
            NavigationStack { WeightEntryView() }
                .presentationDetents([.medium])
        }
    }
}

/// Sets today's body weight, which the nutrition targets use.
struct WeightEntryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var tenths = 700

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                Picker("Kilograms", selection: Binding(get: { tenths / 10 }, set: { tenths = $0 * 10 + tenths % 10 })) {
                    ForEach(25...250, id: \.self) { Text(verbatim: "\($0)").tag($0) }
                }
                .pickerStyle(.wheel)
                Picker(
                    "Tenths of a kilogram",
                    selection: Binding(get: { tenths % 10 }, set: { tenths = tenths / 10 * 10 + $0 })
                ) {
                    ForEach(0...9, id: \.self) {
                        Text(verbatim: "\(Locale.current.decimalSeparator ?? ".")\($0)").tag($0)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: 90)
                Text("kg").font(.headline).foregroundStyle(Color.muted)
            }
            Text("Used for your energy, protein and water targets.").font(.footnote).foregroundStyle(Color.muted)
        }
        .padding()
        .navigationTitle("Your Weight")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if var profile = model.profile {
                        profile.weightKg = Double(tenths) / 10
                        model.save(profile)
                    }
                    dismiss()
                }
            }
        }
        .onAppear {
            if let weight = model.profile?.weightKg { tenths = Int((weight * 10).rounded()) }
        }
    }
}

extension MealSlot {
    /// The meal that fits the time of day.
    static var now: MealSlot {
        switch Calendar.current.component(.hour, from: Date()) {
        case ..<11: .breakfast
        case ..<15: .lunch
        case ..<18: .snack
        default: .dinner
        }
    }
}

struct ConditionsCard: View {
    var room: String
    var conditions: RoomConditions

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(room, systemImage: "house.fill").font(.headline)
            HStack(spacing: 18) {
                if let temperature = conditions.temperatureCelsius {
                    Text(
                        Measurement(value: temperature, unit: UnitTemperature.celsius).formatted(
                            .measurement(width: .abbreviated, usage: .weather)))
                }
                if let humidity = conditions.humidityPercent {
                    Text("\(Int(humidity))% humidity")
                }
                if let co2 = conditions.carbonDioxidePPM {
                    Text("CO₂ \(Int(co2)) ppm")
                }
            }
            .font(.body)
            Text("Updated \(conditions.updated.formatted(.relative(presentation: .named)))").font(.footnote)
                .foregroundStyle(Color.muted)
        }
        .anurjaCard(padding: 20)
    }
}

#if DEBUG
#Preview("Today (sample data)") {
    NavigationStack { TodayView() }.environment(AppModel.preview())
}

#Preview("Readiness, empty") {
    ReadinessCard(snapshot: nil).padding().environment(AppModel.preview())
}
#endif
