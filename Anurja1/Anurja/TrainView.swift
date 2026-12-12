import AnurjaKit
import SwiftUI

struct TrainView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                if let session = model.todaySession() {
                    Button {
                        model.start(WorkoutPlan(session: session))
                    } label: {
                        Label("Start today's session: \(session.name)", systemImage: "play.circle.fill")
                    }
                }
                NavigationLink { StartWorkoutView() } label: {
                    Label("Start a workout", systemImage: "plus.circle")
                }
                if let last = model.workouts.first {
                    Button {
                        model.start(WorkoutPlan(repeating: last))
                    } label: {
                        Label("Repeat last session: \(last.title)", systemImage: "arrow.counterclockwise")
                    }
                }
            }
            if let program = model.program {
                Section("Your program") {
                    NavigationLink { ProgramDetailView(program: program) } label: {
                        VStack(alignment: .leading) {
                            Text(program.name).font(.headline)
                            Text(program.summary).font(.subheadline).foregroundStyle(Color.muted)
                        }
                    }
                }
            }
            Section("Libraries") {
                if model.profile?.mode == .athlete {
                    NavigationLink { SportLibraryView() } label: { Label("Sports", systemImage: "sportscourt") }
                }
                NavigationLink { TrainingTypeLibraryView() } label: { Label("Training types", systemImage: "square.grid.2x2") }
                NavigationLink { ProgramLibraryView() } label: { Label("Programs", systemImage: "calendar") }
                NavigationLink { ExerciseLibraryView() } label: { Label("Exercises", systemImage: "figure.strengthtraining.traditional") }
                NavigationLink { EquipmentLibraryView() } label: { Label("Equipment", systemImage: "dumbbell") }
                NavigationLink { ScanEquipmentView() } label: { Label("Scan gym equipment", systemImage: "qrcode.viewfinder") }
            }
            Section("Exercise detection") {
                NavigationLink { DetectionHomeView() } label: { Label("Camera rep counting", systemImage: "camera.viewfinder") }
            }
            Section("Progress") {
                NavigationLink { WorkoutHistoryView() } label: { Label("History", systemImage: "clock.arrow.circlepath") }
                NavigationLink { PersonalBestsView() } label: { Label("Personal bests", systemImage: "trophy") }
            }
        }
        .navigationTitle("Train")
    }
}

// MARK: - Sports (spec 5)

struct SportLibraryView: View {
    @State private var search = ""

    var body: some View {
        List(SportLibrary.all.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { sport in
            NavigationLink { SportDetailView(sport: sport) } label: {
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
                        model.start(WorkoutPlan(title: sport.name, sportID: sport.id, sessionType: .technique, isPlanned: false, mode: mode))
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
            NavigationLink { TrainingTypeDetailView(type: type) } label: {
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
                    model.start(WorkoutPlan(title: type.name, trainingType: type, sessionType: type.isMuscleStrengthening ? .strength : .conditioning, isPlanned: false, mode: type.loggingMode))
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
            NavigationLink { ProgramDetailView(program: program) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(program.name).font(.headline)
                    Text("\(program.level.name) · \(program.daysPerWeek) days a week · \(program.weeks) weeks").font(.caption).foregroundStyle(Color.muted)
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
            NavigationLink { ExerciseDetailView(exercise: exercise) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                    Text([String(localized: "\(item.sets) × \(item.reps)"), item.target, item.tempo.map { String(localized: "tempo \($0)") }, String(localized: "rest \(item.restSeconds) s")]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
            }
        }
    }
}

// MARK: - Exercises and equipment (spec 8)

struct ExerciseLibraryView: View {
    @State private var search = ""
    @State private var pattern: MovementPattern?

    var body: some View {
        List {
            Picker("Movement", selection: $pattern) {
                Text("All movements").tag(MovementPattern?.none)
                ForEach(MovementPattern.allCases, id: \.self) { Text($0.name).tag(MovementPattern?.some($0)) }
            }
            ForEach(filtered) { exercise in
                NavigationLink { ExerciseDetailView(exercise: exercise) } label: {
                    VStack(alignment: .leading) {
                        Text(exercise.name)
                        Text(exercise.primary.map(\.name).formatted(.list(type: .and))).font(.caption).foregroundStyle(Color.muted)
                    }
                }
            }
        }
        .searchable(text: $search)
        .navigationTitle("Exercises")
    }

    private var filtered: [Exercise] {
        ExerciseLibrary.all.filter { exercise in
            (pattern == nil || exercise.pattern == pattern) && (search.isEmpty || exercise.name.localizedCaseInsensitiveContains(search))
        }
    }
}

struct ExerciseDetailView: View {
    @Environment(AppModel.self) private var model
    var exercise: Exercise

    var body: some View {
        List {
            Section("Muscles") {
                LabeledContent("Main", value: exercise.primary.map(\.name).formatted(.list(type: .and)))
                if !exercise.secondary.isEmpty {
                    LabeledContent("Also works", value: exercise.secondary.map(\.name).formatted(.list(type: .and)))
                }
                LabeledContent("Movement", value: exercise.pattern.name)
            }
            Section("Coaching cues") {
                ForEach(exercise.cues, id: \.self) { Label($0, systemImage: "checkmark.circle") }
            }
            Section("Equipment") {
                ForEach(exercise.equipmentIDs.compactMap(EquipmentLibrary.equipment(id:))) { item in
                    NavigationLink { EquipmentDetailView(equipment: item) } label: { Label(item.name, systemImage: item.symbol) }
                }
            }
            if let last = model.lastSet(of: exercise.id) {
                Section("Last time") {
                    Text(last.loadKg.map { String(localized: "\(last.reps) reps at \($0.formatted()) kg") } ?? String(localized: "\(last.reps) reps"))
                }
            }
            if !exercise.variations.isEmpty {
                Section("Variations") { ForEach(exercise.variations, id: \.self) { Text($0) } }
            }
            let substitutes = ExerciseLibrary.substitutes(for: exercise)
            if !substitutes.isEmpty {
                Section("Machine busy? Try instead") {
                    ForEach(substitutes) { other in
                        NavigationLink(other.name) { ExerciseDetailView(exercise: other) }
                    }
                }
            }
            if exercise.camera != nil {
                Section("Camera rep counting") {
                    NavigationLink { CameraSetupGuideView(exercise: exercise) } label: {
                        Label("Set up the camera", systemImage: "camera.viewfinder")
                    }
                }
            }
            Section {
                Button {
                    model.start(WorkoutPlan(title: exercise.name, sessionType: .strength, isPlanned: false, mode: .setsRepsLoad, items: [Prescription(exercise.id, sets: 3, reps: "8–12")]))
                } label: {
                    Label("Log this exercise", systemImage: "plus.circle")
                }
            }
        }
        .navigationTitle(exercise.name)
    }
}

struct EquipmentLibraryView: View {
    var body: some View {
        List {
            ForEach(EquipmentCategory.allCases) { category in
                let items = EquipmentLibrary.all.filter { $0.category == category }
                if !items.isEmpty {
                    Section(category.name) {
                        ForEach(items) { item in
                            NavigationLink { EquipmentDetailView(equipment: item) } label: { Label(item.name, systemImage: item.symbol) }
                        }
                    }
                }
            }
        }
        .navigationTitle("Equipment")
    }
}

struct EquipmentDetailView: View {
    @Environment(AppModel.self) private var model
    var equipment: Equipment
    @State private var writeResult: String?

    var body: some View {
        List {
            Section {
                LabeledContent("Type", value: equipment.category.name)
                LabeledContent("Connects by", value: equipment.connectivity.name)
            }
            Section("Exercises") {
                ForEach(EquipmentLibrary.exercises(on: equipment.id)) { exercise in
                    NavigationLink(exercise.name) { ExerciseDetailView(exercise: exercise) }
                }
            }
            Section("Tag this machine") {
                Text(EquipmentTag.payload(for: equipment.id)).font(.footnote.monospaced()).textSelection(.enabled)
                if model.services.tags.canWriteNFC {
                    Button("Write an NFC tag") {
                        Task {
                            do {
                                try await model.services.tags.writeNFCTag(EquipmentTag.payload(for: equipment.id))
                                writeResult = String(localized: "Tag written.")
                            } catch {
                                writeResult = String(localized: "The tag could not be written. Try again.")
                            }
                        }
                    }
                } else {
                    Text("Writing NFC tags needs an iPhone with NFC. Print the code above as a QR code instead.").font(.footnote).foregroundStyle(Color.muted)
                }
                if let writeResult { Text(writeResult).font(.footnote) }
            }
        }
        .navigationTitle(equipment.name)
    }
}

/// QR and NFC scanning of gym equipment (spec 8.1).
struct ScanEquipmentView: View {
    @Environment(AppModel.self) private var model
    @State private var code = ""
    @State private var found: Equipment?
    @State private var message: String?

    var body: some View {
        List {
            Section {
                if model.services.tags.canScanQR {
                    QRScannerView { resolve($0) }
                        .frame(height: 260)
                        .listRowInsets(EdgeInsets())
                        .accessibilityLabel("Camera. Point it at the QR code on the machine.")
                } else {
                    Label("QR scanning needs a camera this device does not have.", systemImage: "qrcode.viewfinder").foregroundStyle(Color.muted)
                }
                if model.services.tags.canReadNFC {
                    Button {
                        Task {
                            do {
                                resolve(try await model.services.tags.readNFCTag())
                            } catch {
                                message = String(localized: "No tag was read. Hold the top of your iPhone near the tag.")
                            }
                        }
                    } label: {
                        Label("Tap an NFC tag", systemImage: "wave.3.right")
                    }
                } else {
                    Label("NFC tags are not available on this device.", systemImage: "wave.3.right").foregroundStyle(Color.muted)
                }
            }
            Section("Or enter the code") {
                TextField("Code on the machine", text: $code)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { resolve(code) }
                Button("Look up") { resolve(code) }.disabled(code.isEmpty)
            }
            if let message {
                Section { Text(message) }
            }
        }
        .navigationTitle("Scan equipment")
        .navigationDestination(item: $found) { EquipmentDetailView(equipment: $0) }
    }

    private func resolve(_ payload: String) {
        if let id = EquipmentTag.equipmentID(from: payload), let equipment = EquipmentLibrary.equipment(id: id) {
            message = nil
            found = equipment
        } else {
            message = String(localized: "That code doesn't match any equipment in the library.")
        }
    }
}

#if DEBUG
#Preview("Train (sample data)") {
    NavigationStack { TrainView() }.environment(AppModel.preview())
}

#Preview("Sport detail") {
    NavigationStack { SportDetailView(sport: SportLibrary.all[0]) }.environment(AppModel.preview())
}

#Preview("Exercise detail") {
    NavigationStack { ExerciseDetailView(exercise: ExerciseLibrary.all[0]) }.environment(AppModel.preview())
}

#Preview("Scan equipment") {
    NavigationStack { ScanEquipmentView() }.environment(AppModel.preview())
}
#endif
