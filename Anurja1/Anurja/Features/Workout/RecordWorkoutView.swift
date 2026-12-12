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
                    model.start(
                        WorkoutPlan(
                            title: name, sportID: sportID, event: event, sessionType: sessionType, isPlanned: false,
                            mode: mode))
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
                                Label(
                                    recorder.isPaused ? "Resume" : "Pause",
                                    systemImage: recorder.isPaused ? "play.fill" : "pause.fill")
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
