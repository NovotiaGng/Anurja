import AnurjaKit
import SwiftUI

// MARK: - Start (spec 10.1)

struct StartWorkoutView: View {
    @Environment(AppModel.self) private var model
    @State private var title = ""
    @State private var mode: LoggingMode = .setsRepsLoad
    @State private var sessionType: SessionType = .strength
    @State private var sportID: String?
    @State private var event: String?

    var body: some View {
        Form {
            Section {
                TextField("Workout name", text: $title)
                Picker("Logging", selection: $mode) {
                    ForEach(LoggingMode.allCases) { Label($0.name, systemImage: $0.symbol).tag($0) }
                }
                Picker("Session type", selection: $sessionType) {
                    ForEach(SessionType.allCases) { Text($0.name).tag($0) }
                }
            }
            if let profile = model.profile, profile.mode == .athlete, !profile.allSports.isEmpty {
                Section("Sport") {
                    Picker("Sport", selection: $sportID) {
                        Text("None").tag(String?.none)
                        ForEach(profile.allSports) { Text($0.name).tag(String?.some($0.id)) }
                    }
                    if let sport = sportID.flatMap(SportLibrary.sport(id:)), !sport.events.isEmpty {
                        Picker("Event or position", selection: $event) {
                            Text("None").tag(String?.none)
                            ForEach(sport.events, id: \.self) { Text($0).tag(String?.some($0)) }
                        }
                    }
                }
            }
            if let program = model.program {
                Section("From your program") {
                    ForEach(program.sessions) { session in
                        Button(session.name) { model.start(WorkoutPlan(session: session)) }
                    }
                }
            }
            Section {
                Button {
                    let name = title.isEmpty ? (sportID.flatMap(SportLibrary.sport(id:))?.name ?? mode.name) : title
                    model.start(WorkoutPlan(title: name, sportID: sportID, event: event, sessionType: sessionType, isPlanned: false, mode: mode))
                } label: {
                    Label("Start", systemImage: "play.fill")
                }
            }
        }
        .navigationTitle("Start a workout")
        .onChange(of: sportID) { _, id in
            event = nil
            if let mode = id.flatMap(SportLibrary.sport(id:))?.loggingModes.first { self.mode = mode }
        }
    }
}

// MARK: - Record (spec 10.1, 10.2)

struct RecordWorkoutView: View {
    @Environment(AppModel.self) private var model
    @Bindable var recorder: WorkoutRecorder
    @State private var finishing = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        HStack {
                            Text(recorder.elapsed(at: context.date).clock)
                                .font(.system(.largeTitle, design: .rounded).monospacedDigit().bold())
                                .accessibilityLabel(Text("Elapsed \(recorder.elapsed(at: context.date).minutesText)"))
                            Spacer()
                            Button {
                                recorder.isPaused ? recorder.resume() : recorder.pause()
                            } label: {
                                Label(recorder.isPaused ? "Resume" : "Pause", systemImage: recorder.isPaused ? "play.fill" : "pause.fill")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    if model.services.detection.isCameraInUse {
                        CameraInUseBadge()
                    }
                }
                switch recorder.plan.mode {
                case .setsRepsLoad: SetsPanel(recorder: recorder)
                case .distancePace: DistancePanel(recorder: recorder)
                case .intervals: IntervalsPanel(recorder: recorder)
                case .poolLaps: PoolPanel(recorder: recorder)
                case .attempts: AttemptsPanel(recorder: recorder)
                case .match: MatchPanel(recorder: recorder)
                case .timed: Section { Text("The timer runs until you finish. Add notes at the end.") }
                }
            }
            .navigationTitle(recorder.plan.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard") { confirmDiscard = true }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Finish") { finishing = true }.bold()
                }
            }
            .confirmationDialog("Discard this workout?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard workout", role: .destructive) { model.discardWorkout() }
            }
            .sheet(isPresented: $finishing) {
                FinishWorkoutView()
            }
        }
    }
}

struct CameraInUseBadge: View {
    var body: some View {
        Label("Camera in use", systemImage: "video.fill")
            .font(.footnote.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.alert, in: Capsule())
            .accessibilityLabel(Text("The camera is on"))
    }
}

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
                            Chip(title: "\(item.exercise?.name ?? item.exerciseID) \(recorder.setsDone(for: item.exerciseID))/\(item.sets)",
                                 selected: currentID == item.exerciseID) {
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
                    Text([String(localized: "Target \(item.sets) × \(item.reps)"), item.target].compactMap { $0 }.joined(separator: " · "))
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
                    recorder.logSet(LoggedSet(exerciseID: exercise.id, reps: reps, loadKg: load > 0 ? load : nil, rpe: rpe))
                    model.updateLiveActivity()
                    prefill()
                } label: {
                    Label("Log set", systemImage: "checkmark.circle.fill").font(.headline)
                }
                if exercise.camera != nil {
                    Button { counting = true } label: { Label("Count reps with the camera", systemImage: "camera.viewfinder") }
                }
            }
            Button { picking = true } label: { Label("Log a different exercise", systemImage: "magnifyingglass") }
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
        } else if let item = recorder.plan.items.first(where: { $0.exerciseID == id }), let first = Int(item.reps.prefix { $0.isNumber }) {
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
                Text(set.source.name + (set.source.isEstimate ? " · " + String(localized: "estimate") : "")).font(.caption).foregroundStyle(Color.muted)
            }
            Spacer()
            Text(set.loadKg.map { String(localized: "\(set.reps) × \($0.formatted()) kg") } ?? String(localized: "\(set.reps) reps")).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

struct ExercisePicker: View {
    var pick: (Exercise) -> Void
    @State private var search = ""

    var body: some View {
        List(ExerciseLibrary.all.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { exercise in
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
                TextField("km", value: Binding(get: { recorder.distanceMetres.map { $0 / 1000 } }, set: { recorder.distanceMetres = $0.map { $0 * 1000 } }),
                          format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
            Stepper(value: $lapMetres, in: 50...5000, step: 50) { Text("Lap \(Int(lapMetres)) m") }
            Button { recorder.markSplit(distanceMetres: lapMetres) } label: { Label("Mark lap", systemImage: "flag.fill") }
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
            Button { recorder.markSplit(restSeconds: Double(rest)) } label: { Label("Round done", systemImage: "checkmark.circle.fill") }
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
            Button { recorder.markSplit(distanceMetres: recorder.poolLengthMetres) } label: { Label("Length done", systemImage: "figure.pool.swim") }
            Text("\(recorder.splits.count) lengths · \(Int(recorder.splits.compactMap(\.distanceMetres).reduce(0, +))) m")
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
                        if let distance = split.distanceMetres { Text("\(Int(distance)) m").foregroundStyle(Color.muted) }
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
                        Text(attempt.isFoul ? String(localized: "Foul") : "\(attempt.result.formatted()) \(attempt.unit.name)")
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
            Stepper(value: $recorder.match.minutesPlayed, in: 0...300, step: 5) { Text("\(recorder.match.minutesPlayed) minutes played") }
            Stepper(value: $recorder.match.scoreFor, in: 0...999) { Text("Our score: \(recorder.match.scoreFor)") }
            Stepper(value: $recorder.match.scoreAgainst, in: 0...999) { Text("Their score: \(recorder.match.scoreAgainst)") }
            TextField("Your stats (runs, goals, points, saves…)", text: $recorder.match.stats, axis: .vertical)
        }
    }
}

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
        if let load = workout.sessionLoad { LabeledContent("Session load", value: String(localized: "\(Int(load)) units")) }
        if !workout.sets.isEmpty { LabeledContent("Sets", value: String(localized: "\(workout.sets.count) sets, \(workout.totalReps) reps")) }
        if let distance = workout.totalDistanceMetres {
            LabeledContent("Distance", value: Measurement(value: distance, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road)))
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
                ContentUnavailableView("No workouts yet", systemImage: "clock", description: Text("Finished workouts appear here."))
            }
            ForEach(model.workouts) { workout in
                NavigationLink { WorkoutDetailView(workout: workout) } label: {
                    VStack(alignment: .leading) {
                        Text(workout.title)
                        Text("\(workout.start.formatted(date: .abbreviated, time: .shortened)) · \(workout.duration.minutesText)")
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
                        Text(attempt.isFoul ? String(localized: "Foul") : "\(attempt.result.formatted()) \(attempt.unit.name)")
                    }
                }
            }
            if !workout.note.isEmpty { Section("Notes") { Text(workout.note) } }
            if !workout.coachComments.isEmpty {
                Section("Coach comments") { ForEach(workout.coachComments, id: \.self) { Text($0) } }
            }
            Section {
                Button { model.start(WorkoutPlan(repeating: workout)) } label: { Label("Do this again", systemImage: "arrow.counterclockwise") }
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
                ContentUnavailableView("No personal bests yet", systemImage: "trophy", description: Text("Log sets with weight or results and your bests appear here."))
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
                Text(best.date.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(Color.muted)
            }
            Spacer()
            Text(value).bold().monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        switch best.kind {
        case .estimatedOneRepMax(let id): String(localized: "\(ExerciseLibrary.exercise(id: id)?.name ?? id), estimated 1RM")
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
    return RecordWorkoutView(recorder: WorkoutRecorder(plan: WorkoutPlan(session: ProgramLibrary.all[0].sessions[0]))).environment(model)
}

#Preview("Record, pool (sample)") {
    RecordWorkoutView(recorder: WorkoutRecorder(plan: WorkoutPlan(title: "Swim", sessionType: .conditioning, isPlanned: false, mode: .poolLaps))).environment(AppModel.preview())
}

#Preview("Record, attempts (sample)") {
    RecordWorkoutView(recorder: WorkoutRecorder(plan: WorkoutPlan(title: "Long jump", sessionType: .technique, isPlanned: false, mode: .attempts))).environment(AppModel.preview())
}

#Preview("History (sample)") {
    NavigationStack { WorkoutHistoryView() }.environment(AppModel.preview())
}
#endif
