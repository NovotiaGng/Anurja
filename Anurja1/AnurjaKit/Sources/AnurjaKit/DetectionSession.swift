import Foundation

// MARK: - Classifier

/// Names the exercise from a window of features. The app's implementation
/// runs Anurja's Core ML model; tests use simple ones.
public protocol ExerciseClassifier: Sendable {
    func classify(_ features: [Double]) -> (exerciseID: String, confidence: Double)?
}

// MARK: - Session

/// One detection set: from the body check to the counted reps and cues.
public struct DetectionSession: Sendable {
    public enum Phase: Hashable, Sendable { case lookingForBody, bodyDetected, counting }

    public let mode: DetectionMode
    public private(set) var phase: Phase = .lookingForBody
    public private(set) var exerciseID: String?
    public private(set) var confidence: Double?
    public private(set) var frames: [FrameFeatures] = []
    public private(set) var motion: [MotionSample] = []
    private var segmenter: RepSegmenter?
    private var inViewFrames = 0
    private let classifier: (any ExerciseClassifier)?
    /// Frames of steady full-body view needed before counting starts.
    static let framesToConfirmBody = 10
    /// Seconds of movement the classifier waits for in auto mode.
    static let classifyAfter: TimeInterval = 3

    public init(mode: DetectionMode, exerciseID: String?, classifier: (any ExerciseClassifier)?) {
        self.mode = mode
        self.exerciseID = exerciseID
        self.classifier = classifier
        if let exerciseID, let profile = DetectionProfile.profile(for: exerciseID) {
            segmenter = RepSegmenter(minimumRange: profile.minimumRange)
        }
    }

    public var reps: Int { segmenter?.reps.count ?? 0 }

    public mutating func add(_ frame: PoseFrame) {
        let inView = FeatureExtractor.isBodyInView(frame)
        switch phase {
        case .lookingForBody, .bodyDetected:
            inViewFrames = inView ? inViewFrames + 1 : 0
            phase =
                inViewFrames >= Self.framesToConfirmBody
                ? .counting : (inViewFrames > 0 ? .bodyDetected : .lookingForBody)
            if phase != .counting { return }
        case .counting:
            break
        }
        guard inView, let features = FeatureExtractor.features(frame) else { return }
        frames.append(features)
        if segmenter == nil, let classifier, let first = frames.first, features.time - first.time >= Self.classifyAfter,
            let (id, confidence) = classifier.classify(FeatureExtractor.windowFeatures(frames, motion: motion)),
            let profile = DetectionProfile.profile(for: id) {
            exerciseID = id
            self.confidence = confidence
            var segmenter = RepSegmenter(minimumRange: profile.minimumRange)
            // Count the reps already done while the exercise was being named.
            for earlier in frames {
                if let angle = earlier.angle(profile.primary) { _ = segmenter.add(time: earlier.time, angle: angle) }
            }
            self.segmenter = segmenter
            return
        }
        if let exerciseID, let profile = DetectionProfile.profile(for: exerciseID),
            let angle = features.angle(profile.primary) {
            _ = segmenter?.add(time: features.time, angle: angle)
        }
    }

    public mutating func add(_ samples: [MotionSample]) {
        motion += samples
    }

    /// The set for the athlete to confirm, or nil when nothing was counted
    /// and no exercise is known.
    public mutating func finish() -> DetectedSet? {
        guard let exerciseID, let profile = DetectionProfile.profile(for: exerciseID) else { return nil }
        var reps = segmenter?.validated() ?? []
        for index in reps.indices {
            reps[index].watchConfirmed = WatchConfirmation.confirms(reps[index], motion: motion)
        }
        let watched = reps.compactMap(\.watchConfirmed)
        let visibility = frames.isEmpty ? 0 : frames.map(\.visibility).reduce(0, +) / Double(frames.count)
        // Confidence: how clearly the body was seen, times the share of reps
        // the watch agreed with, times the classifier's confidence in auto mode.
        var score = visibility * (watched.isEmpty ? 0.85 : Double(watched.filter { $0 }.count) / Double(watched.count))
        if mode == .auto { score *= confidence ?? 0 }
        let source: RecordingSource = watched.isEmpty ? .camera : .cameraAndWatch
        var set = DetectedSet(
            exerciseID: exerciseID, reps: reps.count, confidence: (score * 100).rounded() / 100, source: source)
        if !reps.isEmpty {
            let down = reps.map { profile.lowersFirst ? $0.turn - $0.start : $0.end - $0.turn }
            let rise = reps.map { profile.lowersFirst ? $0.end - $0.turn : $0.turn - $0.start }
            set.tempoDownSeconds = (down.reduce(0, +) / Double(down.count) * 10).rounded() / 10
            set.tempoUpSeconds = (rise.reduce(0, +) / Double(rise.count) * 10).rounded() / 10
            set.rangeOfMotionDegrees = (reps.map(\.rangeOfMotion).reduce(0, +) / Double(reps.count)).rounded()
        }
        set.cues = FormAnalyzer.cues(profile: profile, reps: reps, frames: frames)
        return set
    }
}

// MARK: - Data collection

/// One labelled, consented recording for training Anurja's exercise model:
/// landmark points and watch motion only, never video. The participant is
/// a random code, not a name.
public struct LabelledRecording: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var participantCode: String
    public var exerciseID: String
    /// Reps counted by the person collecting, the ground truth.
    public var reps: Int
    public var view: CameraSetup.View
    public var consentDate: Date
    public var recordedAt: Date
    public var libraryVersion: String
    /// True only for generated pipeline-test data, which the trainer refuses
    /// to train a release model on.
    public var isSynthetic: Bool
    public var frames: [PoseFrame]
    public var motion: [MotionSample]

    public init(
        id: UUID = UUID(), participantCode: String, exerciseID: String, reps: Int, view: CameraSetup.View,
        consentDate: Date,
        recordedAt: Date = Date(), libraryVersion: String = LibraryVersion.current, isSynthetic: Bool,
        frames: [PoseFrame], motion: [MotionSample]
    ) {
        self.id = id
        self.participantCode = participantCode
        self.exerciseID = exerciseID
        self.reps = reps
        self.view = view
        self.consentDate = consentDate
        self.recordedAt = recordedAt
        self.libraryVersion = libraryVersion
        self.isSynthetic = isSynthetic
        self.frames = frames
        self.motion = motion
    }

    public var duration: TimeInterval { (frames.last?.time ?? 0) - (frames.first?.time ?? 0) }

    /// Feature windows of `length` seconds, every `hop` seconds, for training
    /// and evaluation. Uses only frames with the whole body in view.
    public func windows(length: TimeInterval = 3, hop: TimeInterval = 1.5) -> [[Double]] {
        let features = frames.filter(FeatureExtractor.isBodyInView).compactMap(FeatureExtractor.features)
        guard let first = features.first?.time, let last = features.last?.time, last - first >= length else {
            return []
        }
        var windows: [[Double]] = []
        var start = first
        while start + length <= last {
            let inside = features.filter { $0.time >= start && $0.time < start + length }
            let wrist = motion.filter { $0.time >= start && $0.time < start + length }
            if inside.count >= 10 { windows.append(FeatureExtractor.windowFeatures(inside, motion: wrist)) }
            start += hop
        }
        return windows
    }
}

// MARK: - Camera frame rate

/// How hard the camera runs (spec 8.6 "Limits"): full rate while the phone
/// is cool, lower in long sessions and when it heats up.
public enum CameraFrameRate {
    public enum Thermal: Int, Sendable { case nominal, fair, serious, critical }

    public static let longSession: TimeInterval = 10 * 60

    public static func target(thermal: Thermal, runningFor seconds: TimeInterval) -> Int {
        switch thermal {
        case .critical: 10
        case .serious: 15
        case .nominal, .fair: seconds >= longSession ? 20 : 30
        }
    }
}
