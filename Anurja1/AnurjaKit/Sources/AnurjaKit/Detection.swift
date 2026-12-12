import Foundation

// Exercise detection pipeline (spec 8.6), pure Swift so every step is tested
// without a camera or a watch. The app feeds it pose frames from MediaPipe
// and motion samples from the watch; nothing here keeps any image.

// MARK: - Inputs

public struct Point3: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    static func - (a: Point3, b: Point3) -> Point3 { Point3(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z) }
    static func + (a: Point3, b: Point3) -> Point3 { Point3(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    func scaled(_ k: Double) -> Point3 { Point3(x: x * k, y: y * k, z: z * k) }
    func dot(_ o: Point3) -> Double { x * o.x + y * o.y + z * o.z }
    var length: Double { dot(self).squareRoot() }
}

/// One camera frame's pose: 33 landmarks in normalised image coordinates and
/// in metres around the hips (MediaPipe world coordinates, y pointing down).
public struct PoseFrame: Codable, Hashable, Sendable {
    /// Seconds since 1970, on the phone's clock.
    public var time: TimeInterval
    public var image: [PoseLandmark]
    public var world: [Point3]

    public init(time: TimeInterval, image: [PoseLandmark], world: [Point3]) {
        self.time = time
        self.image = image
        self.world = world
    }
}

/// One watch motion reading: user acceleration in g and rotation rate in
/// rad/s, with the time already moved onto the phone's clock.
public struct MotionSample: Codable, Hashable, Sendable {
    public var time: TimeInterval
    public var acceleration: Point3
    public var rotation: Point3

    public init(time: TimeInterval, acceleration: Point3, rotation: Point3) {
        self.time = time
        self.acceleration = acceleration
        self.rotation = rotation
    }
}

// MARK: - Clock alignment

/// The watch clock's offset from the phone's, from ping round trips
/// (the NTP method): the phone sends at t0, the watch receives at t1 and
/// replies at t2, the phone receives at t3. The round trip with the
/// smallest delay gives the most trustworthy offset.
public struct ClockOffset: Sendable {
    public struct Exchange: Sendable {
        public var sent: TimeInterval, watchReceived: TimeInterval, watchReplied: TimeInterval, received: TimeInterval

        public init(sent: TimeInterval, watchReceived: TimeInterval, watchReplied: TimeInterval, received: TimeInterval) {
            self.sent = sent
            self.watchReceived = watchReceived
            self.watchReplied = watchReplied
            self.received = received
        }

        var delay: TimeInterval { (received - sent) - (watchReplied - watchReceived) }
        /// Watch time minus phone time.
        var offset: TimeInterval { ((watchReceived - sent) + (watchReplied - received)) / 2 }
    }

    private var exchanges: [Exchange] = []

    public init() {}

    public mutating func add(_ exchange: Exchange) {
        guard exchange.delay >= 0 else { return }
        exchanges.append(exchange)
        if exchanges.count > 16 { exchanges.removeFirst() }
    }

    /// Watch time minus phone time, or nil before any exchange.
    public var offset: TimeInterval? { exchanges.min { $0.delay < $1.delay }?.offset }

    /// Moves a watch timestamp onto the phone's clock.
    public func phoneTime(_ watchTime: TimeInterval) -> TimeInterval? { offset.map { watchTime - $0 } }
}

// MARK: - Features

public enum Joint: String, Codable, CaseIterable, Sendable {
    case leftKnee, rightKnee, leftHip, rightHip, leftElbow, rightElbow, leftShoulder, rightShoulder

    /// Landmark indices (a, vertex, b) of the angle, MediaPipe numbering.
    var landmarks: (Int, Int, Int) {
        switch self {
        case .leftKnee: (23, 25, 27)
        case .rightKnee: (24, 26, 28)
        case .leftHip: (11, 23, 25)
        case .rightHip: (12, 24, 26)
        case .leftElbow: (11, 13, 15)
        case .rightElbow: (12, 14, 16)
        case .leftShoulder: (13, 11, 23)
        case .rightShoulder: (14, 12, 24)
        }
    }
}

/// Pairs that are compared for left-right symmetry.
public enum JointPair: String, Codable, CaseIterable, Sendable {
    case knee, hip, elbow, shoulder

    public var left: Joint {
        switch self { case .knee: .leftKnee; case .hip: .leftHip; case .elbow: .leftElbow; case .shoulder: .leftShoulder }
    }

    public var right: Joint {
        switch self { case .knee: .rightKnee; case .hip: .rightHip; case .elbow: .rightElbow; case .shoulder: .rightShoulder }
    }
}

public struct FrameFeatures: Hashable, Sendable {
    public var time: TimeInterval
    /// Degrees; 180 is a straight limb.
    public var angles: [Joint: Double]
    /// Degrees from vertical of the line from mid-hip to mid-shoulder.
    public var trunkLean: Double
    public var visibility: Double

    public func angle(_ pair: JointPair) -> Double? {
        switch (angles[pair.left], angles[pair.right]) {
        case let (l?, r?): (l + r) / 2
        case let (l?, nil): l
        case let (nil, r?): r
        default: nil
        }
    }
}

public enum FeatureExtractor {
    /// Landmarks that must be visible for a full-body view: shoulders, hips,
    /// knees and ankles.
    static let bodyLandmarks = [11, 12, 23, 24, 25, 26, 27, 28]
    static let minimumVisibility = 0.5

    /// The pre-set check: the whole body is in view.
    public static func isBodyInView(_ frame: PoseFrame) -> Bool {
        guard frame.image.count == 33 else { return false }
        return bodyLandmarks.allSatisfy { index in
            let point = frame.image[index]
            return point.visibility >= minimumVisibility && (0...1).contains(point.x) && (0...1).contains(point.y)
        }
    }

    public static func angle(_ a: Point3, _ vertex: Point3, _ b: Point3) -> Double? {
        let u = a - vertex, v = b - vertex
        let lengths = u.length * v.length
        guard lengths > 1e-9 else { return nil }
        return acos(max(-1, min(1, u.dot(v) / lengths))) * 180 / .pi
    }

    public static func features(_ frame: PoseFrame) -> FrameFeatures? {
        guard frame.world.count == 33, frame.image.count == 33 else { return nil }
        var angles: [Joint: Double] = [:]
        for joint in Joint.allCases {
            let (a, vertex, b) = joint.landmarks
            guard [a, vertex, b].allSatisfy({ frame.image[$0].visibility >= minimumVisibility }) else { continue }
            angles[joint] = angle(frame.world[a], frame.world[vertex], frame.world[b])
        }
        let hips = (frame.world[23] + frame.world[24]).scaled(0.5)
        let shoulders = (frame.world[11] + frame.world[12]).scaled(0.5)
        let trunk = shoulders - hips
        let lean = trunk.length > 1e-9 ? acos(min(1, abs(trunk.y) / trunk.length)) * 180 / .pi : 0
        let visibility = bodyLandmarks.map { frame.image[$0].visibility }.reduce(0, +) / Double(bodyLandmarks.count)
        return FrameFeatures(time: frame.time, angles: angles, trunkLean: lean, visibility: visibility)
    }

    // MARK: Window features for the classifier

    /// Names of the window features, in the order of `windowFeatures`. The
    /// trainer and the app both use this list, so a model and the app agree.
    public static let featureNames: [String] = {
        var names: [String] = []
        for pair in JointPair.allCases {
            for stat in ["mean", "sd", "min", "max", "range"] { names.append("\(pair.rawValue)_\(stat)") }
        }
        names += ["trunk_mean", "trunk_max", "symmetry_knee", "symmetry_elbow"]
        names += ["accel_mean", "accel_sd", "gyro_mean", "gyro_sd"]
        return names
    }()

    /// Summary statistics over a window of frames (and watch motion, if
    /// any; missing watch data is zero).
    public static func windowFeatures(_ frames: [FrameFeatures], motion: [MotionSample]) -> [Double] {
        func stats(_ values: [Double]) -> [Double] {
            guard !values.isEmpty else { return [0, 0, 0, 0, 0] }
            let mean = values.reduce(0, +) / Double(values.count)
            let sd = (values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(values.count)).squareRoot()
            let lo = values.min() ?? 0, hi = values.max() ?? 0
            return [mean, sd, lo, hi, hi - lo]
        }
        var out: [Double] = []
        for pair in JointPair.allCases { out += stats(frames.compactMap { $0.angle(pair) }) }
        let trunk = frames.map(\.trunkLean)
        out += [trunk.isEmpty ? 0 : trunk.reduce(0, +) / Double(trunk.count), trunk.max() ?? 0]
        out += [symmetry(frames, .knee), symmetry(frames, .elbow)]
        let accel = stats(motion.map(\.acceleration.length)), gyro = stats(motion.map(\.rotation.length))
        out += [accel[0], accel[1], gyro[0], gyro[1]]
        return out
    }

    /// Difference in range of motion between left and right, in degrees.
    public static func symmetry(_ frames: [FrameFeatures], _ pair: JointPair) -> Double {
        func range(_ joint: Joint) -> Double? {
            let values = frames.compactMap { $0.angles[joint] }
            guard let lo = values.min(), let hi = values.max() else { return nil }
            return hi - lo
        }
        guard let l = range(pair.left), let r = range(pair.right) else { return 0 }
        return abs(l - r)
    }
}

// MARK: - Per-exercise detection profiles

/// How one exercise is counted and checked from the camera.
public struct DetectionProfile: Hashable, Sendable {
    public let exerciseID: String
    /// The joint whose angle rises and falls once per rep.
    public let primary: JointPair
    /// Smallest change in degrees that counts as a rep.
    public let minimumRange: Double
    /// True when the first half of the rep is the lowering (eccentric) part,
    /// as in a squat; false when the rep starts by lifting, as in a press.
    public let lowersFirst: Bool
    /// Angle at the bottom of a full-depth rep, if depth is checked.
    public let depthTarget: Double?
    /// Most trunk lean, in degrees, before a cue.
    public let trunkLeanLimit: Double?
    public let checksSymmetry: Bool

    public static let all: [DetectionProfile] = [
        DetectionProfile(exerciseID: "back_squat", primary: .knee, minimumRange: 40, lowersFirst: true, depthTarget: 100, trunkLeanLimit: 50, checksSymmetry: true),
        DetectionProfile(exerciseID: "goblet_squat", primary: .knee, minimumRange: 40, lowersFirst: true, depthTarget: 100, trunkLeanLimit: 40, checksSymmetry: true),
        DetectionProfile(exerciseID: "bodyweight_squat", primary: .knee, minimumRange: 40, lowersFirst: true, depthTarget: 100, trunkLeanLimit: 45, checksSymmetry: true),
        DetectionProfile(exerciseID: "split_squat", primary: .knee, minimumRange: 35, lowersFirst: true, depthTarget: 105, trunkLeanLimit: 30, checksSymmetry: false),
        DetectionProfile(exerciseID: "deadlift", primary: .hip, minimumRange: 40, lowersFirst: false, depthTarget: nil, trunkLeanLimit: nil, checksSymmetry: true),
        DetectionProfile(exerciseID: "chest_press", primary: .elbow, minimumRange: 40, lowersFirst: false, depthTarget: nil, trunkLeanLimit: nil, checksSymmetry: true),
        DetectionProfile(exerciseID: "push_up", primary: .elbow, minimumRange: 40, lowersFirst: true, depthTarget: 100, trunkLeanLimit: nil, checksSymmetry: true),
        DetectionProfile(exerciseID: "overhead_press", primary: .elbow, minimumRange: 50, lowersFirst: false, depthTarget: nil, trunkLeanLimit: 20, checksSymmetry: true),
        DetectionProfile(exerciseID: "machine_shoulder_press", primary: .elbow, minimumRange: 50, lowersFirst: false, depthTarget: nil, trunkLeanLimit: 20, checksSymmetry: true),
        DetectionProfile(exerciseID: "lateral_raise", primary: .shoulder, minimumRange: 40, lowersFirst: false, depthTarget: nil, trunkLeanLimit: 20, checksSymmetry: true),
        DetectionProfile(exerciseID: "band_external_rotation", primary: .elbow, minimumRange: 15, lowersFirst: false, depthTarget: nil, trunkLeanLimit: nil, checksSymmetry: false),
        DetectionProfile(exerciseID: "bicep_curl", primary: .elbow, minimumRange: 60, lowersFirst: false, depthTarget: nil, trunkLeanLimit: 20, checksSymmetry: true),
    ]

    public static func profile(for exerciseID: String) -> DetectionProfile? {
        all.first { $0.exerciseID == exerciseID }
    }
}

// MARK: - Rep segmentation

/// One rep. `start` and `end` are when the angle left and came back near
/// the resting position (within a quarter of the exercise's minimum range),
/// so tempo leaves out the slow part right at the top.
public struct DetectedRep: Hashable, Sendable {
    public var start: TimeInterval
    /// When the angle was furthest from where the rep started.
    public var turn: TimeInterval
    public var end: TimeInterval
    /// Angle at the start and at the turning point, degrees.
    public var startAngle: Double
    public var turnAngle: Double
    public var watchConfirmed: Bool?

    public var rangeOfMotion: Double { abs(startAngle - turnAngle) }
}

/// Finds reps in a stream of joint angles. A rep leaves the resting
/// position (the angle where the set started), moves at least half of
/// `minimumRange` away in the same direction as the first rep, and comes
/// back near rest. Smoothing, the near-rest zone and the one-direction rule
/// keep landmark jitter and the return swing from counting as reps.
public struct RepSegmenter: Sendable {
    public let minimumRange: Double
    private let smoothing = 0.35
    private var smoothed: Double?
    private var rest: Double?
    /// The sign of the first rep: -1 when reps close the joint, +1 when they open it.
    private var direction: Double?
    private var lastNearRest: TimeInterval = 0
    private var repStart: (time: TimeInterval, angle: Double)?
    private var extreme: (time: TimeInterval, angle: Double)?
    public private(set) var reps: [DetectedRep] = []

    public init(minimumRange: Double) {
        self.minimumRange = minimumRange
    }

    private var nearZone: Double { minimumRange * 0.25 }

    /// Adds one reading; returns the rep it completes, if any.
    public mutating func add(time: TimeInterval, angle: Double) -> DetectedRep? {
        let value = smoothed.map { $0 + smoothing * (angle - $0) } ?? angle
        smoothed = value
        guard let rest else {
            self.rest = value
            lastNearRest = time
            return nil
        }
        let offset = value - rest
        if let start = repStart, let peak = extreme, let direction {
            if offset * direction > (peak.angle - rest) * direction { extreme = (time, value) }
            guard abs(offset) < nearZone else { return nil }
            let rep = DetectedRep(start: start.time, turn: extreme?.time ?? peak.time, end: time, startAngle: start.angle, turnAngle: extreme?.angle ?? peak.angle)
            repStart = nil
            extreme = nil
            lastNearRest = time
            reps.append(rep)
            return rep
        }
        if abs(offset) < nearZone {
            lastNearRest = time
            // Rest follows slow drift (the athlete shifting) between reps.
            self.rest = rest + 0.1 * offset
        } else if abs(offset) >= minimumRange * 0.5, direction == nil || offset * direction! > 0 {
            if direction == nil { direction = offset > 0 ? 1 : -1 }
            repStart = (lastNearRest, rest)
            extreme = (time, value)
        }
        return nil
    }

    /// The finished reps that moved through at least `minimumRange`.
    public func validated() -> [DetectedRep] {
        reps.filter { $0.rangeOfMotion >= minimumRange }
    }
}

// MARK: - Watch confirmation

public enum WatchConfirmation {
    /// A rep is confirmed when the wrist moved during it: the spread of
    /// acceleration magnitude is above `threshold` g. Returns nil without
    /// watch data for that time.
    public static func confirms(_ rep: DetectedRep, motion: [MotionSample], threshold: Double = 0.05) -> Bool? {
        let inside = motion.filter { $0.time >= rep.start && $0.time <= rep.end }.map(\.acceleration.length)
        guard inside.count >= 5 else { return nil }
        let mean = inside.reduce(0, +) / Double(inside.count)
        let sd = (inside.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(inside.count)).squareRoot()
        return sd >= threshold
    }
}

// MARK: - Form

/// Guidance shown to the athlete and coach, never a medical judgement.
public enum FormCue: String, Codable, CaseIterable, Sendable {
    case depth, trunkLean, symmetry, fastLowering, partialRange
}

public enum FormAnalyzer {
    public static func cues(profile: DetectionProfile, reps: [DetectedRep], frames: [FrameFeatures]) -> [FormCue] {
        guard !reps.isEmpty else { return [] }
        var cues: [FormCue] = []
        if let target = profile.depthTarget, profile.lowersFirst {
            let shallow = reps.filter { $0.turnAngle > target + 10 }.count
            if Double(shallow) / Double(reps.count) > 0.5 { cues.append(.depth) }
        }
        if let limit = profile.trunkLeanLimit, let lean = frames.map(\.trunkLean).max(), lean > limit { cues.append(.trunkLean) }
        if profile.checksSymmetry, FeatureExtractor.symmetry(frames, profile.primary) > 15 { cues.append(.symmetry) }
        let lowering = reps.map { profile.lowersFirst ? $0.turn - $0.start : $0.end - $0.turn }
        if lowering.reduce(0, +) / Double(lowering.count) < 0.6 { cues.append(.fastLowering) }
        let ranges = reps.map(\.rangeOfMotion)
        if let best = ranges.max(), ranges.contains(where: { $0 < best * 0.7 }) { cues.append(.partialRange) }
        return cues
    }
}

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
            phase = inViewFrames >= Self.framesToConfirmBody ? .counting : (inViewFrames > 0 ? .bodyDetected : .lookingForBody)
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
            for earlier in frames { if let angle = earlier.angle(profile.primary) { _ = segmenter.add(time: earlier.time, angle: angle) } }
            self.segmenter = segmenter
            return
        }
        if let exerciseID, let profile = DetectionProfile.profile(for: exerciseID), let angle = features.angle(profile.primary) {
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
        for index in reps.indices { reps[index].watchConfirmed = WatchConfirmation.confirms(reps[index], motion: motion) }
        let watched = reps.compactMap(\.watchConfirmed)
        let visibility = frames.isEmpty ? 0 : frames.map(\.visibility).reduce(0, +) / Double(frames.count)
        // Confidence: how clearly the body was seen, times the share of reps
        // the watch agreed with, times the classifier's confidence in auto mode.
        var score = visibility * (watched.isEmpty ? 0.85 : Double(watched.filter { $0 }.count) / Double(watched.count))
        if mode == .auto { score *= confidence ?? 0 }
        let source: RecordingSource = watched.isEmpty ? .camera : .cameraAndWatch
        var set = DetectedSet(exerciseID: exerciseID, reps: reps.count, confidence: (score * 100).rounded() / 100, source: source)
        if !reps.isEmpty {
            let down = reps.map { profile.lowersFirst ? $0.turn - $0.start : $0.end - $0.turn }
            let up = reps.map { profile.lowersFirst ? $0.end - $0.turn : $0.turn - $0.start }
            set.tempoDownSeconds = (down.reduce(0, +) / Double(down.count) * 10).rounded() / 10
            set.tempoUpSeconds = (up.reduce(0, +) / Double(up.count) * 10).rounded() / 10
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

    public init(id: UUID = UUID(), participantCode: String, exerciseID: String, reps: Int, view: CameraSetup.View, consentDate: Date,
                recordedAt: Date = Date(), libraryVersion: String = LibraryVersion.current, isSynthetic: Bool, frames: [PoseFrame], motion: [MotionSample]) {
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
        guard let first = features.first?.time, let last = features.last?.time, last - first >= length else { return [] }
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
