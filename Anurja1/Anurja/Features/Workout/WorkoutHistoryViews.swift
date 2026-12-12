import AnurjaKit
import SwiftUI

// MARK: - Finish and summary (spec 10.1)

struct FinishWorkoutView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var rpe = 5
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("How hard was it?", selection: $rpe) {
                        ForEach(1...10, id: \.self) { value in
                            Text("\(value) · \(Self.effortWord(value))").tag(value)
                        }
                    }
                    .pickerStyle(.wheel)
                } footer: {
                    Text("Rate the whole session from 1 (very easy) to 10 (maximal). Session load is effort × minutes.")
                }
                Section("Notes") {
                    TextField("How did it feel? Any pain or niggles?", text: $note, axis: .vertical)
                }
            }
            .navigationTitle("Finish workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        dismiss()
                        model.finish(rpe: rpe, note: note)
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    static func effortWord(_ value: Int) -> String {
        switch value {
        case 1...2: String(localized: "Very easy")
        case 3...4: String(localized: "Easy")
        case 5...6: String(localized: "Moderate")
        case 7...8: String(localized: "Hard")
        default: String(localized: "Very hard")
        }
    }
}

struct WorkoutSummaryView: View {
    @Environment(AppModel.self) private var model
    var finished: FinishedWorkout

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Nice work!").font(.largeTitle.bold())
                    Text(finished.workout.title).font(.title3)
                }
                WorkoutStatsRows(workout: finished.workout)
            }
            if !finished.newBests.isEmpty {
                Section("New personal bests") {
                    ForEach(finished.newBests) { PersonalBestRow(best: $0) }
                }
            }
            if !finished.comparison.isEmpty {
                Section("Planned and done") {
                    ForEach(finished.comparison) { row in
                        HStack {
                            Text(ExerciseLibrary.exercise(id: row.exerciseID)?.name ?? row.exerciseID)
                            Spacer()
                            Text("\(row.doneSets) of \(row.plannedSets) sets")
                                .foregroundStyle(row.doneSets >= row.plannedSets ? Color.forest : Color.muted)
                        }
                    }
                }
            }
        }
        .navigationTitle("Summary")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { model.dismissSummary() }
            }
        }
    }
}

struct WorkoutStatsRows: View {
    var workout: Workout

    var body: some View {
        LabeledContent("Duration", value: workout.duration.minutesText)
        if let rpe = workout.rpe { LabeledContent("Effort", value: "\(rpe)/10") }
        if let load = workout.sessionLoad {
            LabeledContent("Session load", value: String(localized: "\(Int(load)) units"))
        }
        if !workout.sets.isEmpty {
            LabeledContent("Sets", value: String(localized: "\(workout.sets.count) sets, \(workout.totalReps) reps"))
        }
        if let distance = workout.totalDistanceMetres {
            LabeledContent(
                "Distance",
                value: Measurement(value: distance, unit: UnitLength.meters).formatted(
                    .measurement(width: .abbreviated, usage: .road)))
        }
        if let match = workout.match { LabeledContent("Score", value: "\(match.scoreFor)–\(match.scoreAgainst)") }
    }
}

// MARK: - History and personal bests (spec 10.3)

struct WorkoutHistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.workouts.isEmpty {
                ContentUnavailableView(
                    "No workouts yet", systemImage: "clock", description: Text("Finished workouts appear here."))
            }
            ForEach(model.workouts) { workout in
                NavigationLink {
                    WorkoutDetailView(workout: workout)
                } label: {
                    VStack(alignment: .leading) {
                        Text(workout.title)
                        Text(
                            """
                            \(workout.start.formatted(date: .abbreviated, time: .shortened)) · \
                            \(workout.duration.minutesText)
                            """
                        )
                        .font(.caption).foregroundStyle(Color.muted)
                    }
                }
            }
            .onDelete { offsets in
                for index in offsets { model.delete(model.workouts[index]) }
            }
        }
        .navigationTitle("History")
    }
}

struct WorkoutDetailView: View {
    @Environment(AppModel.self) private var model
    var workout: Workout

    var body: some View {
        List {
            Section { WorkoutStatsRows(workout: workout) }
            if !workout.sets.isEmpty {
                Section("Sets") { ForEach(workout.sets) { LoggedSetRow(set: $0) } }
            }
            if !workout.splits.isEmpty { SplitsSection(splits: workout.splits) }
            if !workout.attempts.isEmpty {
                Section("Attempts") {
                    ForEach(workout.attempts) { attempt in
                        Text(
                            attempt.isFoul
                                ? String(localized: "Foul") : "\(attempt.result.formatted()) \(attempt.unit.name)")
                    }
                }
            }
            if !workout.note.isEmpty { Section("Notes") { Text(workout.note) } }
            if !workout.coachComments.isEmpty {
                Section("Coach comments") { ForEach(workout.coachComments, id: \.self) { Text($0) } }
            }
            Section {
                Button {
                    model.start(WorkoutPlan(repeating: workout))
                } label: {
                    Label("Do this again", systemImage: "arrow.counterclockwise")
                }
            }
        }
        .navigationTitle(workout.title)
    }
}

struct PersonalBestsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.personalBests.isEmpty {
                ContentUnavailableView(
                    "No personal bests yet", systemImage: "trophy",
                    description: Text("Log sets with weight or results and your bests appear here."))
            }
            ForEach(model.personalBests) { PersonalBestRow(best: $0) }
        }
        .navigationTitle("Personal bests")
    }
}

struct PersonalBestRow: View {
    var best: PersonalBest

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
                Text(best.date.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(
                    Color.muted)
            }
            Spacer()
            Text(value).bold().monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        switch best.kind {
        case .estimatedOneRepMax(let id):
            String(localized: "\(ExerciseLibrary.exercise(id: id)?.name ?? id), estimated 1RM")
        case .bestAttempt(let event): event
        }
    }

    private var value: String {
        switch best.kind {
        case .estimatedOneRepMax: "\(best.value.formatted(.number.precision(.fractionLength(0...1)))) kg"
        case .bestAttempt: best.value.formatted()
        }
    }
}

#if DEBUG
#Preview("Record, sets (sample)") {
    let model = AppModel.preview()
    return RecordWorkoutView(recorder: WorkoutRecorder(plan: WorkoutPlan(session: ProgramLibrary.all[0].sessions[0])))
        .environment(model)
}

#Preview("Record, pool (sample)") {
    RecordWorkoutView(
        recorder: WorkoutRecorder(
            plan: WorkoutPlan(title: "Swim", sessionType: .conditioning, isPlanned: false, mode: .poolLaps))
    ).environment(AppModel.preview())
}

#Preview("Record, attempts (sample)") {
    RecordWorkoutView(
        recorder: WorkoutRecorder(
            plan: WorkoutPlan(title: "Long jump", sessionType: .technique, isPlanned: false, mode: .attempts))
    ).environment(AppModel.preview())
}

#Preview("History (sample)") {
    NavigationStack { WorkoutHistoryView() }.environment(AppModel.preview())
}
#endif
