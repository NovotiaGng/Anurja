import AnurjaKit
import SwiftUI

// MARK: - Sports (spec 5)

struct SportLibraryView: View {
    @State private var search = ""

    var body: some View {
        List(SportLibrary.all.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { sport in
            NavigationLink {
                SportDetailView(sport: sport)
            } label: {
                Label(sport.name, systemImage: sport.symbol)
            }
        }
        .searchable(text: $search)
        .navigationTitle("Sports")
    }
}

struct SportDetailView: View {
    @Environment(AppModel.self) private var model
    var sport: SportProfile

    var body: some View {
        List {
            if !sport.events.isEmpty {
                Section("Events and positions") {
                    FlowLayout {
                        ForEach(sport.events, id: \.self) { FilledChip(title: $0) }
                    }
                }
            }
            Section("What Anurja tracks") {
                ForEach(sport.metrics, id: \.self) { Text($0) }
                LabeledContent("Workload", value: sport.workload.name)
            }
            Section("Logging") {
                ForEach(sport.loggingModes) { mode in
                    Button {
                        model.start(
                            WorkoutPlan(
                                title: sport.name, sportID: sport.id, sessionType: .technique, isPlanned: false,
                                mode: mode))
                    } label: {
                        Label("Log a session: \(mode.name)", systemImage: mode.symbol)
                    }
                }
            }
            if !sport.careRules.isEmpty {
                Section("Care rules") {
                    ForEach(sport.careRules, id: \.self) { rule in
                        Label(rule.guidance, systemImage: "exclamationmark.shield")
                    }
                }
            }
            Section("Training content") {
                ForEach(sport.trainingContent, id: \.self) { Text($0) }
            }
            if !sport.exerciseIDs.isEmpty {
                Section("Key exercises") {
                    ForEach(sport.exerciseIDs.compactMap(ExerciseLibrary.exercise(id:))) { exercise in
                        NavigationLink(exercise.name) { ExerciseDetailView(exercise: exercise) }
                    }
                }
            }
            if let profile = model.profile, profile.primarySportID != sport.id {
                Section {
                    Button("Make this my main sport") {
                        var updated = profile
                        if let old = updated.primarySportID { updated.secondarySportIDs.append(old) }
                        updated.secondarySportIDs.removeAll { $0 == sport.id }
                        updated.primarySportID = sport.id
                        model.save(updated)
                    }
                }
            }
        }
        .navigationTitle(sport.name)
    }
}

// MARK: - Training types and programs (spec 6)

struct TrainingTypeLibraryView: View {
    var body: some View {
        List(TrainingType.allCases) { type in
            NavigationLink {
                TrainingTypeDetailView(type: type)
            } label: {
                Label {
                    VStack(alignment: .leading) {
                        Text(type.name)
                        Text(type.purpose).font(.caption).foregroundStyle(Color.muted).lineLimit(2)
                    }
                } icon: {
                    Image(systemName: type.symbol)
                }
            }
        }
        .navigationTitle("Training types")
    }
}

struct TrainingTypeDetailView: View {
    @Environment(AppModel.self) private var model
    var type: TrainingType

    var body: some View {
        List {
            Section { Text(type.purpose) }
            Section("Key metrics") { ForEach(type.keyMetrics, id: \.self) { Text($0) } }
            Section("Programs") {
                ForEach(ProgramLibrary.all.filter { $0.trainingType == type }) { program in
                    NavigationLink(program.name) { ProgramDetailView(program: program) }
                }
            }
            Section {
                Button {
                    model.start(
                        WorkoutPlan(
                            title: type.name, trainingType: type,
                            sessionType: type.isMuscleStrengthening ? .strength : .conditioning, isPlanned: false,
                            mode: type.loggingMode))
                } label: {
                    Label("Start a \(type.name) session", systemImage: "play.fill")
                }
            }
        }
        .navigationTitle(type.name)
    }
}

struct ProgramLibraryView: View {
    var body: some View {
        List(ProgramLibrary.all) { program in
            NavigationLink {
                ProgramDetailView(program: program)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(program.name).font(.headline)
                    Text("\(program.level.name) · \(program.daysPerWeek) days a week · \(program.weeks) weeks").font(
                        .caption
                    ).foregroundStyle(Color.muted)
                }
            }
        }
        .navigationTitle("Programs")
    }
}

struct ProgramDetailView: View {
    @Environment(AppModel.self) private var model
    var program: ProgramTemplate

    var body: some View {
        List {
            Section {
                Text(program.summary)
                LabeledContent("Level", value: program.level.name)
                LabeledContent("Length", value: String(localized: "\(program.weeks) weeks"))
                LabeledContent("Days a week", value: String(program.daysPerWeek))
                if let deload = program.deloadEvery {
                    LabeledContent("Lighter week", value: String(localized: "Every \(deload) weeks"))
                }
                Text(program.progression).font(.subheadline).foregroundStyle(Color.muted)
            }
            ForEach(program.sessions) { session in
                Section(session.name) {
                    ForEach(session.items) { item in
                        PrescriptionRow(item: item)
                    }
                    Button {
                        model.start(WorkoutPlan(session: session))
                    } label: {
                        Label("Start \(session.name)", systemImage: "play.fill")
                    }
                }
            }
            if model.profile?.programID != program.id, var profile = model.profile {
                Section {
                    Button("Follow this program") {
                        profile.programID = program.id
                        model.save(profile)
                    }
                }
            }
        }
        .navigationTitle(program.name)
    }
}

struct PrescriptionRow: View {
    var item: Prescription

    var body: some View {
        if let exercise = item.exercise {
            NavigationLink {
                ExerciseDetailView(exercise: exercise)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                    Text(
                        [
                            String(localized: "\(item.sets) × \(item.reps)"), item.target,
                            item.tempo.map { String(localized: "tempo \($0)") },
                            String(localized: "rest \(item.restSeconds) s")
                        ]
                        .compactMap { $0 }.joined(separator: " · ")
                    )
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                }
            }
        }
    }
}
