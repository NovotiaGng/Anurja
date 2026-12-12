import AnurjaKit
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ReadinessCard(snapshot: model.readiness)
                TodaySessionCard()
                WeeklyGoalsCard(goals: model.weeklyGoals())
                HydrationCard()
                if let room = model.places.flatMap(\.rooms).first(where: { $0.conditions != nil }), let conditions = room.conditions {
                    ConditionsCard(room: room.name, conditions: conditions)
                }
                DisclaimerText()
            }
            .padding(20)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color.cream)
        .navigationTitle(greeting)
        .refreshable { await model.refresh() }
    }

    private var greeting: String {
        let name = model.profile?.name ?? ""
        return name.isEmpty ? String(localized: "Today") : String(localized: "Hello, \(name)")
    }
}

/// Plain-language readiness with what drove it (spec 7.1).
struct ReadinessCard: View {
    var snapshot: ReadinessSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Readiness").scaledFont(size: 15, weight: .semibold).foregroundStyle(Color.muted)
            if let snapshot {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(snapshot.score)")
                        .scaledFont(size: 48, weight: .bold, relativeTo: .largeTitle)
                        .foregroundStyle(snapshot.band.color)
                    VStack(alignment: .leading) {
                        Label(snapshot.band.label, systemImage: snapshot.band.symbol)
                            .scaledFont(size: 18, weight: .bold)
                            .foregroundStyle(snapshot.band.color)
                        Text(snapshot.band.advice).scaledFont(size: 14).foregroundStyle(Color.ink)
                    }
                }
                .accessibilityElement(children: .combine)
                if snapshot.coachOverride != nil {
                    Text("Your coach set today's status.").scaledFont(size: 13).foregroundStyle(Color.muted)
                }
                ForEach(snapshot.drivers) { driver in
                    HStack(alignment: .top) {
                        Image(systemName: driver.impact >= 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                            .foregroundStyle(driver.impact >= 0 ? Color.forest : Color.alert)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text(driver.input.label).scaledFont(size: 14, weight: .semibold)
                            Text(driver.detail).scaledFont(size: 13).foregroundStyle(Color.muted)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                if !snapshot.missingInputs.isEmpty {
                    Text("Not included today: \(snapshot.missingInputs.map(\.label).formatted(.list(type: .and)))")
                        .scaledFont(size: 13)
                        .foregroundStyle(Color.muted)
                }
                if !snapshot.lowQualityInputs.isEmpty {
                    Text("Counted at half weight because the data is patchy or still building up: \(snapshot.lowQualityInputs.map(\.label).formatted(.list(type: .and)))")
                        .scaledFont(size: 13)
                        .foregroundStyle(Color.muted)
                }
            } else {
                Text("No readiness score yet")
                    .scaledFont(size: 20, weight: .bold)
                Text("Readiness needs a few nights of sleep and heart data from Apple Health or a connected watch. Connect one in More, then Connected devices.")
                    .scaledFont(size: 14)
                    .foregroundStyle(Color.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .anurjaCard()
    }
}

struct TodaySessionCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today's session").scaledFont(size: 15, weight: .semibold).foregroundStyle(Color.muted)
            if let session = model.todaySession() {
                Text(session.name).scaledFont(size: 22, weight: .bold)
                Text(session.items.compactMap { $0.exercise?.name }.formatted(.list(type: .and)))
                    .scaledFont(size: 14)
                    .foregroundStyle(Color.muted)
                    .lineLimit(3)
                if model.readiness?.band == .red {
                    Text("Your readiness is low. A lighter version or mobility work may suit today better.")
                        .scaledFont(size: 13)
                        .foregroundStyle(Color.maroon)
                }
                PrimaryButton(title: "Start session", symbol: "play.fill") {
                    model.start(WorkoutPlan(session: session))
                }
            } else if let next = model.nextSession() {
                Text("Rest day").scaledFont(size: 22, weight: .bold)
                Text("Next: \(next.session.name), \(next.date.formatted(.dateTime.weekday(.wide)))")
                    .scaledFont(size: 14)
                    .foregroundStyle(Color.muted)
                NavigationLink("Log something else") { StartWorkoutView() }
            } else {
                Text("No plan yet").scaledFont(size: 22, weight: .bold)
                NavigationLink("Choose a program") { ProgramLibraryView() }
            }
        }
        .anurjaCard()
    }
}

struct WeeklyGoalsCard: View {
    var goals: WeeklyGoals

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This week").scaledFont(size: 15, weight: .semibold).foregroundStyle(Color.muted)
            GoalBar(title: "Active minutes", value: goals.activeMinutes, target: WeeklyGoals.activeMinutesTarget.lowerBound,
                    detail: String(localized: "\(goals.activeMinutes) of \(WeeklyGoals.activeMinutesTarget.lowerBound)–\(WeeklyGoals.activeMinutesTarget.upperBound) min"))
            GoalBar(title: "Strength days", value: goals.strengthDays, target: WeeklyGoals.strengthDaysTarget,
                    detail: String(localized: "\(goals.strengthDays) of \(WeeklyGoals.strengthDaysTarget) days"))
        }
        .anurjaCard()
    }
}

struct GoalBar: View {
    var title: LocalizedStringKey
    var value: Int
    var target: Int
    var detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).scaledFont(size: 15, weight: .semibold)
                Spacer()
                Text(detail).scaledFont(size: 13).foregroundStyle(Color.muted)
            }
            ProgressView(value: Double(min(value, target)), total: Double(max(target, 1)))
                .tint(value >= target ? Color.forest : Color.terracotta)
        }
        .accessibilityElement(children: .combine)
    }
}

struct HydrationCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let drunk = model.waterMillilitres(on: Date())
        let target = model.targets?.waterMillilitres ?? 0
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Water", systemImage: "drop.fill").scaledFont(size: 15, weight: .semibold).foregroundStyle(Color.muted)
                Spacer()
                Text("\(drunk) of \(target) ml").scaledFont(size: 14, weight: .semibold)
            }
            ProgressView(value: Double(min(drunk, target)), total: Double(max(target, 1))).tint(Color.forest)
            HStack {
                ForEach([250, 500], id: \.self) { amount in
                    Button("+\(amount) ml") { model.logWater(amount) }
                        .buttonStyle(.bordered)
                }
            }
        }
        .anurjaCard()
    }
}

struct ConditionsCard: View {
    var room: String
    var conditions: RoomConditions

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(room, systemImage: "house.fill").scaledFont(size: 15, weight: .semibold).foregroundStyle(Color.muted)
            HStack(spacing: 18) {
                if let temperature = conditions.temperatureCelsius {
                    Text(Measurement(value: temperature, unit: UnitTemperature.celsius).formatted(.measurement(width: .abbreviated, usage: .weather)))
                }
                if let humidity = conditions.humidityPercent {
                    Text("\(Int(humidity))% humidity")
                }
                if let co2 = conditions.carbonDioxidePPM {
                    Text("CO₂ \(Int(co2)) ppm")
                }
            }
            .scaledFont(size: 15)
            Text("Updated \(conditions.updated.formatted(.relative(presentation: .named)))").scaledFont(size: 12).foregroundStyle(Color.muted)
        }
        .anurjaCard()
    }
}

#if DEBUG
#Preview("Today (sample data)") {
    NavigationStack { TodayView() }.environment(AppModel.preview())
}

#Preview("Readiness, empty") {
    ReadinessCard(snapshot: nil).padding()
}
#endif
