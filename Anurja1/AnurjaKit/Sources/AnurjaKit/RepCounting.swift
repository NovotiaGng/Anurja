import Foundation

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
        DetectionProfile(
            exerciseID: "back_squat", primary: .knee, minimumRange: 40, lowersFirst: true, depthTarget: 100,
            trunkLeanLimit: 50, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "goblet_squat", primary: .knee, minimumRange: 40, lowersFirst: true, depthTarget: 100,
            trunkLeanLimit: 40, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "bodyweight_squat", primary: .knee, minimumRange: 40, lowersFirst: true, depthTarget: 100,
            trunkLeanLimit: 45, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "split_squat", primary: .knee, minimumRange: 35, lowersFirst: true, depthTarget: 105,
            trunkLeanLimit: 30, checksSymmetry: false),
        DetectionProfile(
            exerciseID: "deadlift", primary: .hip, minimumRange: 40, lowersFirst: false, depthTarget: nil,
            trunkLeanLimit: nil, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "chest_press", primary: .elbow, minimumRange: 40, lowersFirst: false, depthTarget: nil,
            trunkLeanLimit: nil, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "push_up", primary: .elbow, minimumRange: 40, lowersFirst: true, depthTarget: 100,
            trunkLeanLimit: nil, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "overhead_press", primary: .elbow, minimumRange: 50, lowersFirst: false, depthTarget: nil,
            trunkLeanLimit: 20, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "machine_shoulder_press", primary: .elbow, minimumRange: 50, lowersFirst: false,
            depthTarget: nil, trunkLeanLimit: 20, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "lateral_raise", primary: .shoulder, minimumRange: 40, lowersFirst: false, depthTarget: nil,
            trunkLeanLimit: 20, checksSymmetry: true),
        DetectionProfile(
            exerciseID: "band_external_rotation", primary: .elbow, minimumRange: 15, lowersFirst: false,
            depthTarget: nil, trunkLeanLimit: nil, checksSymmetry: false),
        DetectionProfile(
            exerciseID: "bicep_curl", primary: .elbow, minimumRange: 60, lowersFirst: false, depthTarget: nil,
            trunkLeanLimit: 20, checksSymmetry: true)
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
            let rep = DetectedRep(
                start: start.time, turn: extreme?.time ?? peak.time, end: time, startAngle: start.angle,
                turnAngle: extreme?.angle ?? peak.angle)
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
        let deviation = (inside.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(inside.count)).squareRoot()
        return deviation >= threshold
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
        if let limit = profile.trunkLeanLimit, let lean = frames.map(\.trunkLean).max(), lean > limit {
            cues.append(.trunkLean)
        }
        if profile.checksSymmetry, FeatureExtractor.symmetry(frames, profile.primary) > 15 { cues.append(.symmetry) }
        let lowering = reps.map { profile.lowersFirst ? $0.turn - $0.start : $0.end - $0.turn }
        if lowering.reduce(0, +) / Double(lowering.count) < 0.6 { cues.append(.fastLowering) }
        let ranges = reps.map(\.rangeOfMotion)
        if let best = ranges.max(), ranges.contains(where: { $0 < best * 0.7 }) { cues.append(.partialRange) }
        return cues
    }
}
