import AnurjaKit
import SwiftUI

/// Entry to camera rep counting (spec 8.6).
struct DetectionHomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                Text(
                    """
                    Prop your phone up, step back, and Anurja counts your reps from your body's movement. \
                    Everything runs on your device.
                    """
                )
                if model.services.detection.availability == .unavailable {
                    Label(
                        "Camera rep counting is not available on this device. You can still log every set by hand.",
                        systemImage: "info.circle"
                    )
                    .foregroundStyle(Color.muted)
                }
            }
            Section("Exercises it can count") {
                ForEach(ExerciseLibrary.detectable) { exercise in
                    NavigationLink {
                        CameraSetupGuideView(exercise: exercise)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(exercise.name)
                            if let camera = exercise.camera {
                                Text("\(camera.view.name) view · \(camera.distanceMetres.formatted()) m away").font(
                                    .caption
                                ).foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
            }
            Section("Privacy") {
                NavigationLink {
                    ClipConsentView()
                } label: {
                    Label("Camera and video", systemImage: "video.badge.checkmark")
                }
                NavigationLink {
                    DataCollectionView()
                } label: {
                    Label("Data collection for model training", systemImage: "list.bullet.clipboard")
                }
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
                    SetupStep(
                        number: 1, symbol: "arrow.left.and.right",
                        text: String(localized: "Stand \(camera.distanceMetres.formatted()) m from the phone."))
                    SetupStep(
                        number: 2, symbol: "rotate.3d",
                        text: String(localized: "Use a \(camera.view.name.lowercased()) view."))
                    SetupStep(number: 3, symbol: "iphone", text: camera.heightNote)
                    SetupStep(number: 4, symbol: "lightbulb", text: camera.tip)
                    SetupStep(
                        number: 5, symbol: "person.fill.viewfinder",
                        text: String(
                            localized: "Your whole body, head to feet, must be in the frame. Good light helps."))
                }
            }
            Section("Form cues") {
                ForEach(exercise.cues, id: \.self) { Text($0) }
            }
            Section {
                Button {
                    counting = true
                } label: {
                    Label("Start counting", systemImage: "camera.viewfinder").font(.headline)
                }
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
                    model.start(
                        WorkoutPlan(
                            title: exercise.name, sessionType: .strength, isPlanned: false, mode: .setsRepsLoad,
                            items: [Prescription(exercise.id, sets: 3, reps: "8–12")]))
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
                        Label("Camera counting isn't available", systemImage: "camera.badge.ellipsis")
                    } description: {
                        Text(
                            """
                            This device has no camera Anurja can use for counting. Count your reps and log the set \
                            by hand.
                            """
                        )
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
            if detection.canDetectExercise {
                Picker("Mode", selection: $mode) {
                    Text(DetectionMode.auto.label).tag(DetectionMode.auto)
                    Text(DetectionMode.assisted.label).tag(DetectionMode.assisted)
                }
                .pickerStyle(.segmented)
            }
            Text(mode.summary).font(.footnote).foregroundStyle(Color.muted)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 20).fill(Color.black)
                if let camera = detection as? CameraDetection, detection.isCameraInUse {
                    CameraPreview(session: camera.capture).clipShape(RoundedRectangle(cornerRadius: 20))
                }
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
            #if DEBUG
            if let camera = detection as? CameraDetection, camera.isCameraInUse {
                let stats = camera.diagnostics
                let battery = stats.batteryUsedPercent.map { String(format: "%.1f", $0) } ?? "?"
                let fps = "\(Int(stats.processedFramesPerSecond.rounded()))/\(stats.targetFramesPerSecond) fps"
                Text(verbatim: "\(fps) · thermal \(stats.thermal.rawValue) · battery −\(battery)%")
                .font(.caption2.monospaced()).foregroundStyle(Color.muted)
            }
            #endif
            Text("\(detection.liveReps)")
                .font(.system(size: 72, weight: .bold, design: .rounded).monospacedDigit())
                .accessibilityLabel(Text("\(detection.liveReps) reps"))
            HStack {
                Button(detection.state == .idle ? "Start" : "Restart") {
                    detection.start(mode: mode, exerciseID: mode == .assisted ? exerciseID : nil)
                }
                .buttonStyle(.bordered)
                Button("End set") {
                    detected =
                        detection.finishSet()
                        ?? DetectedSet(exerciseID: exerciseID, reps: detection.liveReps, confidence: 0, source: .camera)
                }
                .buttonStyle(.borderedProminent)
                .disabled(detection.state != .counting && detection.state != .bodyDetected)
            }
        }
        .padding()
    }

    @ViewBuilder
    private var statusBanner: some View {
        let text: LocalizedStringKey? =
            switch detection.state {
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
