import AnurjaKit
import Charts
import SwiftUI

/// Squad overview with green, amber and red flags (spec 4.2).
struct SquadOverviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.squad.isEmpty {
                ContentUnavailableView(
                    "No athletes yet", systemImage: "person.3",
                    description: Text(
                        """
                        Athletes appear here when they invite you from Anurja and you open their invitation on this \
                        device.
                        """
                    ))
            }
            ForEach(ReadinessBand.allCases.reversed(), id: \.self) { band in
                let athletes = model.squad.filter { $0.readiness?.band == band }
                if !athletes.isEmpty {
                    Section {
                        ForEach(athletes) { AthleteRow(athlete: $0) }
                    } header: {
                        Label(band.label, systemImage: band.symbol).foregroundStyle(band.color)
                    }
                }
            }
            let unknown = model.squad.filter { $0.readiness == nil }
            if !unknown.isEmpty {
                Section("No readiness today") { ForEach(unknown) { AthleteRow(athlete: $0) } }
            }
        }
        .navigationTitle("Squad")
        .refreshable { await model.refresh() }
    }
}

struct AthleteRow: View {
    var athlete: AthleteSummary

    var body: some View {
        NavigationLink {
            AthleteDetailView(athlete: athlete)
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(athlete.name).font(.headline)
                    if let sport = athlete.sportID.flatMap(SportLibrary.sport(id:)) {
                        Text(sport.name).font(.caption).foregroundStyle(Color.muted)
                    }
                }
                Spacer()
                if let readiness = athlete.readiness {
                    Text("\(readiness.score)").font(.title3.bold().monospacedDigit()).foregroundStyle(
                        readiness.band.color)
                }
                if LoadRatio(weeks: athlete.weeklyLoad).isSpike {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.amber).accessibilityLabel(
                        Text("Load spike"))
                }
            }
        }
    }
}

/// This week's load against the average of the weeks before it.
struct LoadRatio {
    var ratio: Double?

    init(weeks: [Double]) {
        guard weeks.count >= 2, let last = weeks.last else { return }
        let earlier = weeks.dropLast()
        let average = earlier.reduce(0, +) / Double(earlier.count)
        ratio = average > 0 ? last / average : nil
    }

    /// A rise of more than half over the recent average (spec 7.3).
    var isSpike: Bool { (ratio ?? 0) > 1.5 }
}

struct AthleteDetailView: View {
    var athlete: AthleteSummary

    var body: some View {
        List {
            if let readiness = athlete.readiness {
                Section { ReadinessCard(snapshot: readiness).listRowInsets(EdgeInsets()) }
            }
            Section("Weekly load") {
                SeriesChart(values: athlete.weeklyLoad, label: "Load", color: .terracotta)
                if let ratio = LoadRatio(weeks: athlete.weeklyLoad).ratio {
                    Text(
                        "This week is \(ratio.formatted(.percent.precision(.fractionLength(0)))) of the recent average."
                    )
                    .font(.footnote).foregroundStyle(
                        LoadRatio(weeks: athlete.weeklyLoad).isSpike ? Color.maroon : Color.muted)
                }
            }
            Section("Sleep (hours)") { SeriesChart(values: athlete.sleepHours, label: "Sleep", color: .forest) }
            Section("Heart rate variability (ms)") { SeriesChart(values: athlete.hrv, label: "HRV", color: .sage) }
            if let adherence = athlete.nutritionAdherence {
                Section("Nutrition") {
                    LabeledContent("Days on target", value: adherence.formatted(.percent.precision(.fractionLength(0))))
                }
            }
            if !athlete.recentWorkouts.isEmpty {
                Section("Recent workouts") {
                    ForEach(athlete.recentWorkouts) { workout in
                        NavigationLink(workout.title) { WorkoutDetailView(workout: workout) }
                    }
                }
            }
        }
        .navigationTitle(athlete.name)
    }
}

struct SeriesChart: View {
    var values: [Double]
    var label: String
    var color: Color

    var body: some View {
        if values.isEmpty {
            Text("Not shared").font(.footnote).foregroundStyle(Color.muted)
        } else {
            Chart(Array(values.enumerated()), id: \.offset) { index, value in
                LineMark(x: .value("Point", index), y: .value(label, value))
                    .foregroundStyle(color)
                PointMark(x: .value("Point", index), y: .value(label, value))
                    .foregroundStyle(color)
            }
            .chartXAxis(.hidden)
            .frame(height: 120)
        }
    }
}

struct CompareAthletesView: View {
    @Environment(AppModel.self) private var model
    @State private var selected: Set<String> = []

    var body: some View {
        let chosen = model.squad.filter { selected.contains($0.id) }
        List {
            Section("Choose athletes") {
                if model.squad.isEmpty {
                    Text("No athletes have shared data with you yet.").foregroundStyle(Color.muted)
                }
                ForEach(model.squad) { athlete in
                    Button {
                        if selected.contains(athlete.id) {
                            selected.remove(athlete.id)
                        } else {
                            selected.insert(athlete.id)
                        }
                    } label: {
                        HStack {
                            Text(athlete.name).foregroundStyle(Color.ink)
                            Spacer()
                            if selected.contains(athlete.id) {
                                Image(systemName: "checkmark").foregroundStyle(Color.terracotta)
                            }
                        }
                    }
                    .accessibilityAddTraits(selected.contains(athlete.id) ? .isSelected : [])
                }
            }
            if chosen.count >= 2 {
                Section("Readiness") {
                    Chart(chosen) { athlete in
                        BarMark(
                            x: .value("Athlete", athlete.name), y: .value("Readiness", athlete.readiness?.score ?? 0)
                        )
                        .foregroundStyle(athlete.readiness?.band.color ?? Color.muted)
                    }
                    .frame(height: 180)
                }
                Section("This week's load") {
                    Chart(chosen) { athlete in
                        BarMark(x: .value("Athlete", athlete.name), y: .value("Load", athlete.weeklyLoad.last ?? 0))
                            .foregroundStyle(Color.terracotta)
                    }
                    .frame(height: 180)
                }
            }
        }
        .navigationTitle("Compare")
    }
}

/// Builds a session by dragging exercises into it (spec 4.2).
struct PlanBuilderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var picking = false
    @State private var name = ""
    @State private var items: [Prescription] = []
    @State private var search = ""
    @State private var dropTargeted = false

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if sizeClass == .regular {
                List {
                    Section("Library") {
                        ForEach(
                            ExerciseLibrary.all.filter {
                                search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)
                            }
                        ) { exercise in
                            HStack {
                                Text(exercise.name)
                                Spacer()
                                Button {
                                    add(exercise.id)
                                } label: {
                                    Image(systemName: "plus.circle")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel(Text("Add \(exercise.name)"))
                            }
                            .draggable(exercise.id)
                        }
                    }
                }
                .searchable(text: $search)
                .frame(maxWidth: 360)
            }
            List {
                Section {
                    TextField("Session name", text: $name)
                }
                Section {
                    if items.isEmpty {
                        Text("Drag exercises here, or tap +.").foregroundStyle(Color.muted)
                    }
                    ForEach($items) { $item in
                        VStack(alignment: .leading) {
                            Text(item.exercise?.name ?? item.exerciseID).font(.headline)
                            Stepper(value: $item.sets, in: 1...10) { Text("\(item.sets) sets") }
                            TextField("Reps", text: $item.reps)
                        }
                    }
                    .onMove { items.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { items.remove(atOffsets: $0) }
                    if sizeClass != .regular {
                        Button {
                            picking = true
                        } label: {
                            Label("Add exercise", systemImage: "plus")
                        }
                    }
                } header: {
                    Text("Session")
                }
                Section {
                    Button {
                        model.start(
                            WorkoutPlan(
                                title: name.isEmpty ? String(localized: "Custom session") : name,
                                sessionType: .strength, isPlanned: true, mode: .setsRepsLoad, items: items))
                    } label: {
                        Label("Start this session", systemImage: "play.fill")
                    }
                    .disabled(items.isEmpty)
                } footer: {
                    Text(
                        """
                        Plans start on this device. Sending a plan to an athlete is not part of sharing yet: \
                        athletes share their data with you, not the other way.
                        """
                    )
                }
            }
            .dropDestination(for: String.self) { ids, _ in
                ids.forEach(add)
                return !ids.isEmpty
            } isTargeted: {
                dropTargeted = $0
            }
            .overlay {
                if dropTargeted {
                    RoundedRectangle(cornerRadius: 12).stroke(Color.terracotta, lineWidth: 3).allowsHitTesting(false)
                }
            }
        }
        .navigationTitle("Plan builder")
        .toolbar { EditButton() }
        .sheet(isPresented: $picking) {
            NavigationStack {
                ExercisePicker { exercise in
                    add(exercise.id)
                    picking = false
                }
            }
        }
    }

    private func add(_ id: String) {
        guard ExerciseLibrary.exercise(id: id) != nil, !items.contains(where: { $0.exerciseID == id }) else { return }
        items.append(Prescription(id, sets: 3, reps: "8–10"))
    }
}

/// Gym control panel: scenes and heat-stress alerts (spec 4.3).
struct GymControlView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(AppSettings.maxTemperatureKey) private var maxTemperature = HeatAlertLimits().maxTemperatureCelsius
    @AppStorage(AppSettings.maxHumidityKey) private var maxHumidity = HeatAlertLimits().maxHumidityPercent

    var body: some View {
        let gyms = model.places.filter { $0.kind == .gym }
        let limits = HeatAlertLimits(maxTemperatureCelsius: maxTemperature, maxHumidityPercent: maxHumidity)
        List {
            if gyms.isEmpty {
                Section {
                    Label(
                        "Connect your gym's Home app to see rooms and run scenes. This arrives in a coming update.",
                        systemImage: "building.2"
                    )
                    .foregroundStyle(Color.muted)
                }
            }
            ForEach(gyms) { gym in
                Section(gym.name) {
                    ForEach(gym.rooms) { room in
                        if let conditions = room.conditions {
                            VStack(alignment: .leading) {
                                ConditionsCard(room: room.name, conditions: conditions)
                                if limits.isExceeded(by: conditions) {
                                    Label(
                                        "Too hot or humid for hard training. Cool the room or move to lighter work.",
                                        systemImage: "thermometer.sun.fill"
                                    )
                                    .foregroundStyle(Color.alert)
                                }
                            }
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }
                    }
                    ForEach(gym.scenes) { scene in
                        Button {
                            Task { await model.run(scene, in: gym) }
                        } label: {
                            Label(scene.name, systemImage: "play.circle")
                        }
                    }
                }
            }
            Section("Heat alert limits") {
                Stepper(value: $maxTemperature, in: 24...40) { Text("Above \(Int(maxTemperature)) °C") }
                Stepper(value: $maxHumidity, in: 40...95, step: 5) { Text("Above \(Int(maxHumidity))% humidity") }
            }
        }
        .navigationTitle("Gym control")
    }
}

#if DEBUG
#Preview("Squad (sample data)") {
    let model = AppModel.preview()
    return NavigationStack { SquadOverviewView() }.environment(model).task { await model.refresh() }
}

#Preview("Plan builder") {
    NavigationStack { PlanBuilderView() }.environment(AppModel.preview())
}

#Preview("Gym control") {
    NavigationStack { GymControlView() }.environment(AppModel.preview())
}
#endif
