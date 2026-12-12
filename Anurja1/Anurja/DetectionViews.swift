import AnurjaKit
import SwiftUI

/// Entry to camera rep counting (spec 8.6).
struct DetectionHomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                Text("Prop your phone up, step back, and Anurja counts your reps from your body's movement. Everything runs on your device.")
                if model.services.detection.availability == .unavailable {
                    Label("Camera rep counting is not available in this version. You can still log every set by hand.", systemImage: "info.circle")
                        .foregroundStyle(Color.muted)
                }
            }
            Section("Exercises it can count") {
                ForEach(ExerciseLibrary.detectable) { exercise in
                    NavigationLink { CameraSetupGuideView(exercise: exercise) } label: {
                        VStack(alignment: .leading) {
                            Text(exercise.name)
                            if let camera = exercise.camera {
                                Text("\(camera.view.name) view · \(camera.distanceMetres.formatted()) m away").font(.caption).foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
            }
            Section("Privacy") {
                NavigationLink { ClipConsentView() } label: { Label("Saving clips for your coach", systemImage: "video.badge.checkmark") }
            }
        }
        .navigationTitle("Camera rep counting")
    }
}

/// Per-exercise placement and angle tips.
struct CameraSetupGuideView: View {
    @Environment(AppModel.self) private var model
    var exercise: Exercise
    @State private var counting = false
    @State private var saved: LoggedSet?

    var body: some View {
        List {
            if let camera = exercise.camera {
                Section("Where to put your phone") {
                    SetupStep(number: 1, symbol: "arrow.left.and.right", text: String(localized: "Stand \(camera.distanceMetres.formatted()) m from the phone."))
                    SetupStep(number: 2, symbol: "rotate.3d", text: String(localized: "Use a \(camera.view.name.lowercased()) view."))
                    SetupStep(number: 3, symbol: "iphone", text: camera.heightNote)
                    SetupStep(number: 4, symbol: "lightbulb", text: camera.tip)
                    SetupStep(number: 5, symbol: "person.fill.viewfinder", text: String(localized: "Your whole body, head to feet, must be in the frame. Good light helps."))
                }
            }
            Section("Form cues") {
                ForEach(exercise.cues, id: \.self) { Text($0) }
            }
            Section {
                Button { counting = true } label: { Label("Start counting", systemImage: "camera.viewfinder").font(.headline) }
            }
            if let saved {
                Section("Logged") { LoggedSetRow(set: saved) }
            }
        }
        .navigationTitle(exercise.name)
        .sheet(isPresented: $counting) {
            LiveDetectionView(exerciseID: exercise.id) { set in
                saved = set
                if let recorder = model.recorder {
                    recorder.logSet(set)
                } else {
                    model.start(WorkoutPlan(title: exercise.name, sessionType: .strength, isPlanned: false, mode: .setsRepsLoad, items: [Prescription(exercise.id, sets: 3, reps: "8–12")]))
                    model.recorder?.logSet(set)
                }
            }
        }
    }
}

struct SetupStep: View {
    var number: Int
    var symbol: String
    var text: String

    var body: some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color.terracotta)
        }
        .accessibilityLabel(Text("Step \(number). \(text)"))
    }
}

/// The live count with the pose overlay, the full-body check and the
/// camera-in-use indicator. Ends with confirm-or-correct for every set.
struct LiveDetectionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var exerciseID: String
    var onConfirm: (LoggedSet) -> Void
    @State private var mode: DetectionMode = .assisted
    @State private var detected: DetectedSet?

    private var detection: any ExerciseDetectionService { model.services.detection }

    var body: some View {
        NavigationStack {
            Group {
                switch detection.availability {
                case .unavailable:
                    ContentUnavailableView {
                        Label("Camera counting isn't available yet", systemImage: "camera.badge.ellipsis")
                    } description: {
                        Text("Count your reps and log the set by hand. Camera counting arrives in a coming update.")
                    } actions: {
                        Button("Log by hand") {
                            detected = DetectedSet(exerciseID: exerciseID, reps: 0, confidence: 0, source: .manual)
                        }
                    }
                case .permissionDenied:
                    ContentUnavailableView {
                        Label("Camera access is off", systemImage: "video.slash")
                    } description: {
                        Text("Allow camera access for Anurja in Settings to count reps.")
                    } actions: {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            Link("Open Settings", destination: url)
                        }
                    }
                case .ready:
                    liveView
                }
            }
            .navigationTitle(ExerciseLibrary.exercise(id: exerciseID)?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .sheet(item: Binding(get: { detected.map(IdentifiedSet.init) }, set: { detected = $0?.set })) { item in
                SetConfirmationView(detected: item.set) { set in
                    onConfirm(set)
                    dismiss()
                }
            }
        }
        .onDisappear { detection.stop() }
    }

    private var liveView: some View {
        VStack(spacing: 14) {
            Picker("Mode", selection: $mode) {
                Text(DetectionMode.auto.label).tag(DetectionMode.auto)
                Text(DetectionMode.assisted.label).tag(DetectionMode.assisted)
            }
            .pickerStyle(.segmented)
            Text(mode.summary).font(.footnote).foregroundStyle(Color.muted)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 20).fill(Color.black)
                PoseOverlay(landmarks: detection.landmarks)
                if detection.isCameraInUse {
                    CameraInUseBadge().padding(10)
                }
                VStack {
                    Spacer()
                    statusBanner
                }
                .frame(maxWidth: .infinity)
                .padding(12)
            }
            .aspectRatio(3 / 4, contentMode: .fit)
            .accessibilityElement(children: .contain)
            Text("\(detection.liveReps)")
                .font(.system(size: 72, weight: .bold, design: .rounded).monospacedDigit())
                .accessibilityLabel(Text("\(detection.liveReps) reps"))
            HStack {
                Button(detection.state == .idle ? "Start" : "Restart") {
                    detection.start(mode: mode, exerciseID: mode == .assisted ? exerciseID : nil)
                }
                .buttonStyle(.bordered)
                Button("End set") {
                    detected = detection.finishSet() ?? DetectedSet(exerciseID: exerciseID, reps: detection.liveReps, confidence: 0, source: .camera)
                }
                .buttonStyle(.borderedProminent)
                .disabled(detection.state != .counting && detection.state != .bodyDetected)
            }
        }
        .padding()
    }

    @ViewBuilder
    private var statusBanner: some View {
        let text: LocalizedStringKey? = switch detection.state {
        case .idle: "Press Start, then step back."
        case .lookingForBody: "Step back until your whole body is in the frame."
        case .bodyDetected: "Full body detected. Start your set."
        case .counting: nil
        case .paused: "Paused"
        }
        if let text {
            Text(text)
                .font(.headline)
                .foregroundStyle(.white)
                .padding(10)
                .background(.black.opacity(0.6), in: Capsule())
        }
    }
}

private struct IdentifiedSet: Identifiable {
    let id = UUID()
    var set: DetectedSet
}

/// Draws the 33 pose landmarks and the skeleton.
struct PoseOverlay: View {
    var landmarks: [PoseLandmark]

    var body: some View {
        Canvas { context, size in
            guard landmarks.count == 33 else { return }
            func point(_ index: Int) -> CGPoint { CGPoint(x: landmarks[index].x * size.width, y: landmarks[index].y * size.height) }
            var bones = Path()
            for (a, b) in PoseLandmark.connections where landmarks[a].visibility > 0.5 && landmarks[b].visibility > 0.5 {
                bones.move(to: point(a))
                bones.addLine(to: point(b))
            }
            context.stroke(bones, with: .color(.green), lineWidth: 3)
            for index in landmarks.indices where landmarks[index].visibility > 0.5 {
                let p = point(index)
                context.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(.white))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Confirm or correct the detected set before it is saved (spec 8.6).
struct SetConfirmationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var detected: DetectedSet
    var save: (LoggedSet) -> Void
    @State private var exerciseID = ""
    @State private var reps = 0
    @State private var load: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                if detected.source != .manual {
                    Section {
                        Label(confidenceText, systemImage: "sparkles")
                        if detected.confidence < 0.6 {
                            Text("Anurja isn't sure about this one. Please check the count.").foregroundStyle(Color.maroon)
                        }
                    }
                }
                Section("Your set") {
                    Picker("Exercise", selection: $exerciseID) {
                        ForEach(ExerciseLibrary.all) { Text($0.name).tag($0.id) }
                    }
                    Stepper(value: $reps, in: 0...200) { Text("\(reps) reps") }
                    Stepper(value: $load, in: 0...500, step: 2.5) { Text("\(load.formatted()) kg") }
                }
                if let note = detected.rangeOfMotionNote {
                    Section("Range of motion") { Text(note) }
                }
                if !detected.formCues.isEmpty {
                    Section("Form cues") { ForEach(detected.formCues, id: \.self) { Text($0) } }
                }
            }
            .navigationTitle("Check your set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save set") {
                        let corrected = exerciseID != detected.exerciseID || reps != detected.reps
                        save(LoggedSet(exerciseID: exerciseID, reps: reps, loadKg: load > 0 ? load : nil,
                                       source: corrected ? .manual : detected.source, confidence: corrected ? nil : detected.confidence))
                    }
                    .disabled(reps == 0)
                }
            }
            .onAppear {
                exerciseID = detected.exerciseID
                reps = detected.reps
                load = model.lastSet(of: detected.exerciseID)?.loadKg ?? 0
            }
        }
    }

    private var confidenceText: String {
        String(localized: "Counted by \(detected.source.name.lowercased()), \(Int((detected.confidence * 100).rounded()))% sure")
    }
}

/// Separate consent before any detection video is saved (spec 8.6, 13).
struct ClipConsentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                Text("Anurja never saves camera video unless you turn this on. When it is on, a short clip of each detected set is kept so your coach can review your form. Clips are deleted after 30 days, or when you turn this off.")
            }
            if let profile = model.profile {
                Section {
                    Toggle("Save clips for coach review", isOn: Binding(get: { profile.savesDetectionClips }, set: { value in
                        var updated = profile
                        updated.savesDetectionClips = value
                        model.save(updated)
                    }))
                    .disabled(profile.isMinor && profile.parentalConsent == nil)
                } footer: {
                    if profile.isMinor {
                        Text(profile.parentalConsent == nil ? "A parent or guardian must consent before clips can be saved." : "Your parent or guardian has consented.")
                    }
                }
            }
        }
        .navigationTitle("Saving clips")
    }
}

#if DEBUG
#Preview("Camera setup guide") {
    NavigationStack { CameraSetupGuideView(exercise: ExerciseLibrary.detectable[0]) }.environment(AppModel.preview())
}

#Preview("Live detection (unavailable)") {
    LiveDetectionView(exerciseID: "back_squat") { _ in }.environment(AppModel.preview())
}

#Preview("Set confirmation (sample)") {
    SetConfirmationView(detected: DetectedSet(exerciseID: "back_squat", reps: 8, confidence: 0.52, source: .camera, formCues: ["Sample cue: knees track over toes"])) { _ in }
        .environment(AppModel.preview())
}

#Preview("Pose overlay (sample)") {
    PoseOverlay(landmarks: (0..<33).map { PoseLandmark(x: 0.3 + Double($0 % 5) * 0.1, y: 0.1 + Double($0) * 0.025, visibility: 1) })
        .background(Color.black)
        .frame(width: 300, height: 400)
}
#endif
