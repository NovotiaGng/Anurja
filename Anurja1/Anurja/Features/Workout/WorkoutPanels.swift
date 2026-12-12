import AnurjaKit
import SwiftUI

struct SetsPanel: View {
    @Environment(AppModel.self) private var model
    @Bindable var recorder: WorkoutRecorder
    @State private var exerciseID: String?
    @State private var reps = 8
    @State private var load: Double = 20
    @State private var rpe: Int?
    @State private var picking = false
    @State private var counting = false

    var body: some View {
        Section {
            if !recorder.plan.items.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(Array(recorder.plan.items.enumerated()), id: \.offset) { index, item in
                            Chip(
                                title:
                                    """
                                    \(item.exercise?.name ?? item.exerciseID) \
                                    \(recorder.setsDone(for: item.exerciseID))/\(item.sets)
                                    """,
                                selected: currentID == item.exerciseID
                            ) {
                                recorder.currentIndex = index
                                exerciseID = nil
                                prefill()
                            }
                        }
                    }
                }
            }
            if let exercise = currentID.flatMap(ExerciseLibrary.exercise(id:)) {
                Text(exercise.name).font(.title3.bold())
                if let item = recorder.plan.items.first(where: { $0.exerciseID == exercise.id }) {
                    Text(
                        [String(localized: "Target \(item.sets) × \(item.reps)"), item.target].compactMap { $0 }.joined(
                            separator: " · ")
                    )
                    .font(.subheadline).foregroundStyle(Color.muted)
                }
                Stepper(value: $reps, in: 0...100) { Text("\(reps) reps") }
                if !exercise.equipmentIDs.contains("none") || exercise.metrics.contains(.load) {
                    Stepper(value: $load, in: 0...500, step: 2.5) { Text("\(load.formatted()) kg") }
                }
                Picker("Effort (RPE)", selection: $rpe) {
                    Text("Skip").tag(Int?.none)
                    ForEach(1...10, id: \.self) { Text("\($0)").tag(Int?.some($0)) }
                }
                Button {
                    recorder.logSet(
                        LoggedSet(exerciseID: exercise.id, reps: reps, loadKg: load > 0 ? load : nil, rpe: rpe))
                    model.updateLiveActivity()
                    prefill()
                } label: {
                    Label("Log set", systemImage: "checkmark.circle.fill").font(.headline)
                }
                if exercise.camera != nil {
                    Button {
                        counting = true
                    } label: {
                        Label("Count reps with the camera", systemImage: "camera.viewfinder")
                    }
                }
            }
            Button {
                picking = true
            } label: {
                Label("Log a different exercise", systemImage: "magnifyingglass")
            }
        }
        .sheet(isPresented: $picking) {
            NavigationStack {
                ExercisePicker { exercise in
                    exerciseID = exercise.id
                    picking = false
                    prefill()
                }
            }
        }
        .sheet(isPresented: $counting) {
            if let id = currentID {
                LiveDetectionView(exerciseID: id) { set in
                    recorder.logSet(set)
                    model.updateLiveActivity()
                }
            }
        }
        .onAppear { prefill() }
        if let restEnd = recorder.restEndsAt, restEnd > Date() {
            Section("Rest") {
                HStack {
                    Text(timerInterval: Date()...restEnd, countsDown: true).font(.title2.monospacedDigit())
                    Spacer()
                    Button("Skip rest") { recorder.skipRest() }
                }
            }
        }
        if !recorder.sets.isEmpty {
            Section("Logged sets") {
                ForEach(recorder.sets.reversed()) { set in
                    LoggedSetRow(set: set)
                }
                .onDelete { offsets in
                    let reversed = Array(recorder.sets.reversed())
                    for index in offsets { recorder.removeSet(id: reversed[index].id) }
                }
            }
        }
    }

    private var currentID: String? { exerciseID ?? recorder.currentPrescription?.exerciseID }

    /// Pre-fills from the last time this exercise was logged (spec 8.3).
    private func prefill() {
        guard let id = currentID else { return }
        let last = recorder.sets.last { $0.exerciseID == id } ?? model.lastSet(of: id)
        if let last {
            reps = last.reps
            load = last.loadKg ?? 0
        } else if let item = recorder.plan.items.first(where: { $0.exerciseID == id }),
            let first = Int(item.reps.prefix { $0.isNumber }) {
            reps = first
        }
    }
}

struct LoggedSetRow: View {
    var set: LoggedSet

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(ExerciseLibrary.exercise(id: set.exerciseID)?.name ?? set.exerciseID)
                Text(set.source.name + (set.source.isEstimate ? " · " + String(localized: "estimate") : "")).font(
                    .caption
                ).foregroundStyle(Color.muted)
            }
            Spacer()
            Text(
                set.loadKg.map { String(localized: "\(set.reps) × \($0.formatted()) kg") }
                    ?? String(localized: "\(set.reps) reps")
            ).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

struct ExercisePicker: View {
    var pick: (Exercise) -> Void
    @State private var search = ""

    var body: some View {
        let matches = ExerciseLibrary.all.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
        List(matches) { exercise in
            Button(exercise.name) { pick(exercise) }
        }
        .searchable(text: $search)
        .navigationTitle("Choose an exercise")
    }
}

struct DistancePanel: View {
    @Bindable var recorder: WorkoutRecorder
    @State private var lapMetres: Double = 400

    var body: some View {
        Section("Distance") {
            LabeledContent("Total (km)") {
                TextField(
                    "km",
                    value: Binding(
                        get: { recorder.distanceMetres.map { $0 / 1000 } },
                        set: { recorder.distanceMetres = $0.map { $0 * 1000 } }),
                    format: .number.precision(.fractionLength(0...2))
                )
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
            }
            Stepper(value: $lapMetres, in: 50...5000, step: 50) { Text("Lap \(Int(lapMetres)) m") }
            Button {
                recorder.markSplit(distanceMetres: lapMetres)
            } label: {
                Label("Mark lap", systemImage: "flag.fill")
            }
        }
        SplitsSection(splits: recorder.splits)
    }
}

struct IntervalsPanel: View {
    @Bindable var recorder: WorkoutRecorder
    @State private var rest = 60

    var body: some View {
        Section("Rounds") {
            Stepper(value: $rest, in: 0...600, step: 15) { Text("Rest after round \(rest) s") }
            Button {
                recorder.markSplit(restSeconds: Double(rest))
            } label: {
                Label("Round done", systemImage: "checkmark.circle.fill")
            }
        }
        SplitsSection(splits: recorder.splits)
    }
}

struct PoolPanel: View {
    @Bindable var recorder: WorkoutRecorder

    var body: some View {
        Section("Pool") {
            Picker("Pool length", selection: $recorder.poolLengthMetres) {
                Text("25 m").tag(25.0)
                Text("50 m").tag(50.0)
                Text("25 yd").tag(22.86)
            }
            Picker("Stroke", selection: $recorder.stroke) {
                ForEach(SwimStroke.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            Button {
                recorder.markSplit(distanceMetres: recorder.poolLengthMetres)
            } label: {
                Label("Length done", systemImage: "figure.pool.swim")
            }
            Text(
                "\(recorder.splits.count) lengths · \(Int(recorder.splits.compactMap(\.distanceMetres).reduce(0, +))) m"
            )
        }
        SplitsSection(splits: recorder.splits)
    }
}

struct SplitsSection: View {
    var splits: [Split]

    var body: some View {
        if !splits.isEmpty {
            Section("Splits") {
                ForEach(Array(splits.enumerated()), id: \.element.id) { index, split in
                    HStack {
                        Text("\(index + 1)")
                        Spacer()
                        if let distance = split.distanceMetres {
                            Text("\(Int(distance)) m").foregroundStyle(Color.muted)
                        }
                        Text(split.seconds.clock).monospacedDigit()
                    }
                }
            }
        }
    }
}

struct AttemptsPanel: View {
    @Bindable var recorder: WorkoutRecorder
    @State private var result: Double?
    @State private var unit: AttemptUnit = .metres
    @State private var foul = false

    var body: some View {
        Section("New attempt") {
            LabeledContent("Result") {
                TextField("Result", value: $result, format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
            Picker("Unit", selection: $unit) {
                ForEach(AttemptUnit.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            Toggle("Foul or no mark", isOn: $foul)
            Button("Add attempt") {
                recorder.addAttempt(Attempt(result: result ?? 0, unit: unit, isFoul: foul))
                result = nil
                foul = false
            }
            .disabled(result == nil && !foul)
        }
        if !recorder.attempts.isEmpty {
            Section("Attempts") {
                ForEach(Array(recorder.attempts.enumerated()), id: \.element.id) { index, attempt in
                    HStack {
                        Text("\(index + 1)")
                        Spacer()
                        Text(
                            attempt.isFoul
                                ? String(localized: "Foul") : "\(attempt.result.formatted()) \(attempt.unit.name)"
                        )
                        .foregroundStyle(attempt.isFoul ? Color.alert : Color.ink)
                    }
                }
            }
        }
    }
}

struct MatchPanel: View {
    @Bindable var recorder: WorkoutRecorder

    var body: some View {
        Section("Match") {
            Stepper(value: $recorder.match.minutesPlayed, in: 0...300, step: 5) {
                Text("\(recorder.match.minutesPlayed) minutes played")
            }
            Stepper(value: $recorder.match.scoreFor, in: 0...999) { Text("Our score: \(recorder.match.scoreFor)") }
            Stepper(value: $recorder.match.scoreAgainst, in: 0...999) {
                Text("Their score: \(recorder.match.scoreAgainst)")
            }
            TextField("Your stats (runs, goals, points, saves…)", text: $recorder.match.stats, axis: .vertical)
        }
    }
}
