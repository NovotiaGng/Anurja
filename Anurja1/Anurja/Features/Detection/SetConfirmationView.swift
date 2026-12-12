import AnurjaKit
import SwiftUI

struct IdentifiedSet: Identifiable {
    let id = UUID()
    var set: DetectedSet
}

/// Draws the 33 pose landmarks and the skeleton.
struct PoseOverlay: View {
    var landmarks: [PoseLandmark]

    var body: some View {
        Canvas { context, size in
            guard landmarks.count == 33 else { return }
            func point(_ index: Int) -> CGPoint {
                CGPoint(x: landmarks[index].x * size.width, y: landmarks[index].y * size.height)
            }
            var bones = Path()
            for (start, end) in PoseLandmark.connections
            where landmarks[start].visibility > 0.5 && landmarks[end].visibility > 0.5 {
                bones.move(to: point(start))
                bones.addLine(to: point(end))
            }
            context.stroke(bones, with: .color(.green), lineWidth: 3)
            for index in landmarks.indices where landmarks[index].visibility > 0.5 {
                let dot = point(index)
                context.fill(
                    Path(ellipseIn: CGRect(x: dot.x - 4, y: dot.y - 4, width: 8, height: 8)), with: .color(.white))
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
                            Text("Anurja isn't sure about this one. Please check the count.").foregroundStyle(
                                Color.maroon)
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
                if detected.rangeOfMotionDegrees != nil || detected.tempoDownSeconds != nil {
                    Section("How it moved") {
                        if let range = detected.rangeOfMotionDegrees {
                            LabeledContent("Range of motion", value: "\(Int(range))°")
                        }
                        if let down = detected.tempoDownSeconds, let lift = detected.tempoUpSeconds {
                            LabeledContent(
                                "Tempo",
                                value: String(
                                    localized: "\(down.formatted()) s lowering, \(lift.formatted()) s lifting"))
                        }
                    }
                }
                if !detected.cues.isEmpty {
                    Section {
                        ForEach(detected.cues, id: \.self) { Text($0.text) }
                    } header: {
                        Text("Form cues")
                    } footer: {
                        Text("Guidance from the camera, which can be wrong. It is not a medical judgement.")
                    }
                }
            }
            .navigationTitle("Check your set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save set") {
                        let corrected = exerciseID != detected.exerciseID || reps != detected.reps
                        save(
                            LoggedSet(
                                exerciseID: exerciseID, reps: reps, loadKg: load > 0 ? load : nil,
                                source: corrected ? .manual : detected.source,
                                confidence: corrected ? nil : detected.confidence))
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
        String(
            localized:
                "Counted by \(detected.source.name.lowercased()), \(Int((detected.confidence * 100).rounded()))% sure")
    }
}

/// Separate consent before any detection video is saved (spec 8.6, 13).
struct ClipConsentView: View {
    var body: some View {
        Form {
            Section {
                Text(
                    """
                    Anurja does not save camera video. Each frame is read on your device to find your body's \
                    position and then let go. Only the results are kept: the exercise, reps, tempo, range of motion \
                    and form cues.
                    """
                )
                Text(
                    """
                    Saving clips for coach review is not part of this version. If it is added, it will be off until \
                    you turn it on, and a parent or guardian will need to agree for anyone under 18.
                    """
                )
            }
        }
        .navigationTitle("Camera and video")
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
    SetConfirmationView(
        detected: DetectedSet(
            exerciseID: "back_squat", reps: 8, confidence: 0.52, source: .camera, rangeOfMotionDegrees: 72,
            cues: [.depth])
    ) { _ in }
    .environment(AppModel.preview())
}

#Preview("Pose overlay (sample)") {
    PoseOverlay(
        landmarks: (0..<33).map {
            PoseLandmark(x: 0.3 + Double($0 % 5) * 0.1, y: 0.1 + Double($0) * 0.025, visibility: 1)
        }
    )
    .background(Color.black)
    .frame(width: 300, height: 400)
}
#endif
