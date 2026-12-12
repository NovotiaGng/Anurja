import AnurjaKit
import SwiftUI

/// Labelled recordings on this device, one protected JSON file each.
enum RecordingStore {
    static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Anurja/Recordings", directoryHint: .isDirectory)
    }

    static func save(_ recording: LabelledRecording) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(recording)
        try data.write(to: url(recording.id), options: [.atomic, .completeFileProtection])
    }

    static func url(_ id: UUID) -> URL { folder.appending(path: id.uuidString + ".json") }

    static func all() -> [LabelledRecording] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(LabelledRecording.self, from: Data(contentsOf: $0)) }
            .sorted { $0.recordedAt > $1.recordedAt }
    }

    static func delete(_ id: UUID) {
        try? FileManager.default.removeItem(at: url(id))
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}

/// Data collection mode (spec 8.6 "Models"): records labelled landmark sets,
/// with each participant's consent, to train Anurja's exercise model.
/// Adults only. No video is kept, only the 33 points per frame.
struct DataCollectionView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("collection.participantCode") private var participantCode = ""
    @State private var consented = false
    @State private var consentDate: Date?
    @State private var exerciseID = ExerciseLibrary.detectable.first?.id ?? ""
    @State private var recordings = RecordingStore.all()
    @State private var recording = false

    var body: some View {
        List {
            Section {
                Text(
                    """
                    Record sets so Anurja can learn to recognise exercises. Anurja keeps the body points it finds \
                    in each frame and the watch's motion, never the video. Recordings stay on this device until you \
                    export them.
                    """
                )
            }
            if model.profile?.isMinor ?? true {
                Section {
                    Label("Data collection is for adults only.", systemImage: "person.badge.shield.checkmark")
                        .foregroundStyle(Color.muted)
                }
            } else if model.services.detection.availability != .ready {
                Section {
                    Label(
                        "Data collection needs camera counting, which is not available on this device.",
                        systemImage: "camera.badge.ellipsis"
                    ).foregroundStyle(Color.muted)
                }
            } else {
                Section {
                    LabeledContent("Participant code", value: participantCode.isEmpty ? "–" : participantCode)
                    Button("New participant") { newParticipant() }
                    Toggle(
                        """
                        The participant is 18 or over and agrees to their body points and motion from these \
                        recordings being used to train Anurja's exercise model. They can ask for them to be deleted \
                        at any time.
                        """,
                        isOn: $consented
                    )
                    .onChange(of: consented) { _, agreed in consentDate = agreed ? Date() : nil }
                } header: {
                    Text("Participant")
                } footer: {
                    Text(
                        """
                        A random code, not a name. Give each person a new code, and ask each person for consent \
                        before recording them.
                        """
                    )
                }
                Section("Recording") {
                    Picker("Exercise", selection: $exerciseID) {
                        ForEach(ExerciseLibrary.detectable) { Text($0.name).tag($0.id) }
                    }
                    Button {
                        recording = true
                    } label: {
                        Label("Record a set", systemImage: "record.circle")
                    }
                    .disabled(!consented || participantCode.isEmpty)
                }
            }
            if !recordings.isEmpty {
                Section {
                    ForEach(recordings) { item in
                        VStack(alignment: .leading) {
                            Text(
                                """
                                \(ExerciseLibrary.exercise(id: item.exerciseID)?.name ?? item.exerciseID) · \
                                \(item.reps) reps
                                """
                            )
                            Text(
                                """
                                \(item.participantCode) · \
                                \(item.recordedAt.formatted(date: .abbreviated, time: .shortened))
                                """
                            ).font(.caption).foregroundStyle(Color.muted)
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { recordings[$0].id }.forEach(RecordingStore.delete)
                        recordings = RecordingStore.all()
                    }
                    ShareLink(items: recordings.map { RecordingStore.url($0.id) }) {
                        Label("Export recordings", systemImage: "square.and.arrow.up")
                    }
                } header: {
                    Text("Saved recordings")
                } footer: {
                    Text(
                        """
                        Exported files go to the team training the model with AnurjaModelTrainer. Swipe to delete a \
                        recording.
                        """
                    )
                }
            }
        }
        .navigationTitle("Data collection")
        .onAppear { if participantCode.isEmpty { newParticipant() } }
        .fullScreenCover(isPresented: $recording) {
            if let camera = model.services.detection as? CameraDetection, let consentDate {
                CollectionRecordingView(
                    camera: camera, exerciseID: exerciseID, participantCode: participantCode, consentDate: consentDate
                ) {
                    recordings = RecordingStore.all()
                }
            }
        }
    }

    private func newParticipant() {
        participantCode = "P-" + UUID().uuidString.prefix(8)
        consented = false
    }
}

/// Records one labelled set, then asks for the true rep count.
private struct CollectionRecordingView: View {
    @Environment(\.dismiss) private var dismiss
    let camera: CameraDetection
    let exerciseID: String
    let participantCode: String
    let consentDate: Date
    let onSaved: () -> Void
    @State private var captured: (frames: [PoseFrame], motion: [MotionSample])?
    @State private var reps = 0
    @State private var error: String?

    private var exercise: Exercise? { ExerciseLibrary.exercise(id: exerciseID) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                if captured == nil {
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 20).fill(Color.black)
                        if camera.isCameraInUse {
                            CameraPreview(session: camera.capture).clipShape(RoundedRectangle(cornerRadius: 20))
                        }
                        PoseOverlay(landmarks: camera.landmarks)
                        if camera.isCameraInUse { CameraInUseBadge().padding(10) }
                    }
                    .aspectRatio(3 / 4, contentMode: .fit)
                    if let setup = exercise?.camera {
                        Text("\(setup.view.name), \(setup.distanceMetres.formatted()) m away. \(setup.tip)").font(
                            .footnote
                        ).foregroundStyle(Color.muted)
                    }
                    Button("Stop recording") {
                        captured = camera.finishRecording()
                        reps = camera.liveReps
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Form {
                        Section {
                            Stepper(value: $reps, in: 0...200) { Text("\(reps) reps") }
                        } header: {
                            Text("How many reps were done?")
                        } footer: {
                            Text("Count them yourself; this is what the model learns from.")
                        }
                        if let error { Text(error).foregroundStyle(Color.maroon) }
                    }
                }
            }
            .padding()
            .navigationTitle(exercise?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard") {
                        camera.stop()
                        dismiss()
                    }
                }
                if captured != nil {
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
                }
            }
        }
        .onAppear { camera.start(mode: .assisted, exerciseID: exerciseID, collecting: true) }
    }

    private func save() {
        guard let captured else { return }
        let recording = LabelledRecording(
            participantCode: participantCode, exerciseID: exerciseID, reps: reps, view: exercise?.camera?.view ?? .side,
            consentDate: consentDate, isSynthetic: false, frames: captured.frames, motion: captured.motion)
        do {
            try RecordingStore.save(recording)
            onSaved()
            dismiss()
        } catch {
            self.error = String(localized: "The recording could not be saved. Free up some space and try again.")
        }
    }
}
