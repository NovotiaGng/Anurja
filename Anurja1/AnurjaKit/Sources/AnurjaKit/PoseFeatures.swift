import Foundation

// MARK: - Features

public enum Joint: String, Codable, CaseIterable, Sendable {
    case leftKnee, rightKnee, leftHip, rightHip, leftElbow, rightElbow, leftShoulder, rightShoulder

    /// Landmark indices of the angle's two ends and its vertex, MediaPipe numbering.
    struct Landmarks {
        var first: Int
        var vertex: Int
        var second: Int
    }

    var landmarks: Landmarks {
        switch self {
        case .leftKnee: Landmarks(first: 23, vertex: 25, second: 27)
        case .rightKnee: Landmarks(first: 24, vertex: 26, second: 28)
        case .leftHip: Landmarks(first: 11, vertex: 23, second: 25)
        case .rightHip: Landmarks(first: 12, vertex: 24, second: 26)
        case .leftElbow: Landmarks(first: 11, vertex: 13, second: 15)
        case .rightElbow: Landmarks(first: 12, vertex: 14, second: 16)
        case .leftShoulder: Landmarks(first: 13, vertex: 11, second: 23)
        case .rightShoulder: Landmarks(first: 14, vertex: 12, second: 24)
        }
    }
}

/// Pairs that are compared for left-right symmetry.
public enum JointPair: String, Codable, CaseIterable, Sendable {
    case knee, hip, elbow, shoulder

    public var left: Joint {
        switch self {
        case .knee: .leftKnee
        case .hip: .leftHip
        case .elbow: .leftElbow
        case .shoulder: .leftShoulder
        }
    }

    public var right: Joint {
        switch self {
        case .knee: .rightKnee
        case .hip: .rightHip
        case .elbow: .rightElbow
        case .shoulder: .rightShoulder
        }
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
        case let (left?, right?): (left + right) / 2
        case let (left?, nil): left
        case let (nil, right?): right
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

    public static func angle(_ first: Point3, _ vertex: Point3, _ second: Point3) -> Double? {
        let arm1 = first - vertex, arm2 = second - vertex
        let lengths = arm1.length * arm2.length
        guard lengths > 1e-9 else { return nil }
        return acos(max(-1, min(1, arm1.dot(arm2) / lengths))) * 180 / .pi
    }

    public static func features(_ frame: PoseFrame) -> FrameFeatures? {
        guard frame.world.count == 33, frame.image.count == 33 else { return nil }
        var angles: [Joint: Double] = [:]
        for joint in Joint.allCases {
            let points = joint.landmarks
            let (first, vertex, second) = (points.first, points.vertex, points.second)
            guard [first, vertex, second].allSatisfy({ frame.image[$0].visibility >= minimumVisibility }) else {
                continue
            }
            angles[joint] = angle(frame.world[first], frame.world[vertex], frame.world[second])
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
            let deviation = (values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(values.count))
                .squareRoot()
            let low = values.min() ?? 0, high = values.max() ?? 0
            return [mean, deviation, low, high, high - low]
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
            guard let low = values.min(), let high = values.max() else { return nil }
            return high - low
        }
        guard let left = range(pair.left), let right = range(pair.right) else { return 0 }
        return abs(left - right)
    }
}
