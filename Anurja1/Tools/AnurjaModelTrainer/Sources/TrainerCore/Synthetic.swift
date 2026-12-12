import AnurjaKit
import Foundation

/// SYNTHETIC DATA FOR PIPELINE TESTS ONLY. Generates stick-figure poses from
/// geometry so the trainer can be run end to end without real recordings.
/// Every recording it makes has `isSynthetic = true`, and the trainer
/// refuses it unless told this is a pipeline test.
public enum SyntheticRecordings {
    struct Pose { var knee = 170.0, elbow = 165.0, shoulder = 10.0, lean = 5.0 }

    /// How each synthetic exercise moves over one rep (phase 0...1).
    static func pose(_ exerciseID: String, phase: Double, range: Double) -> Pose {
        let wave = (1 - cos(2 * .pi * phase)) / 2
        var pose = Pose()
        switch exerciseID {
        case "back_squat": pose.knee = 170 - 85 * range * wave; pose.lean = 10 + 25 * range * wave
        case "bicep_curl": pose.elbow = 165 - 120 * range * wave
        case "overhead_press": pose.shoulder = 90 + 80 * range * wave; pose.elbow = 90 + 80 * range * wave
        case "deadlift": pose.lean = 5 + 60 * range * wave; pose.knee = 170 - 25 * range * wave
        default: break
        }
        return pose
    }

    struct Vector {
        // swiftlint:disable:next identifier_name
        var x, y, z: Double
        static func + (lhs: Vector, rhs: Vector) -> Vector {
            Vector(x: lhs.x + rhs.x, y: lhs.y + rhs.y, z: lhs.z + rhs.z)
        }
        func scaled(_ factor: Double) -> Vector { Vector(x: x * factor, y: y * factor, z: z * factor) }
        var point: Point3 { Point3(x: x, y: y, z: z) }
    }

    /// A direction at `degrees` from `unit`, turned in the y-z plane.
    static func turn(_ unit: Vector, _ degrees: Double) -> Vector {
        let radians = degrees * .pi / 180, perpendicular = Vector(x: 0, y: -unit.z, z: unit.y)
        return unit.scaled(cos(radians)) + perpendicular.scaled(sin(radians))
    }

    static func frame(_ pose: Pose, time: TimeInterval, scale: Double, noise: inout Noise) -> PoseFrame {
        var world = Array(repeating: Point3(x: 0, y: 0, z: 0), count: 33)
        let lean = pose.lean * .pi / 180
        let trunkUp = Vector(x: 0, y: -cos(lean), z: sin(lean))
        for (side, offset) in [(0, -0.1), (1, 0.1)] {
            let hip = Vector(x: offset * scale, y: 0, z: 0)
            let shoulder = hip + trunkUp.scaled(0.5 * scale) + Vector(x: offset * scale, y: 0, z: 0)
            let knee = hip + Vector(x: 0, y: 0.45 * scale, z: 0)
            let ankle = knee + turn(Vector(x: 0, y: -1, z: 0), pose.knee + noise.next(2)).scaled(0.45 * scale)
            let towardsHip = Vector(x: -trunkUp.x, y: -trunkUp.y, z: -trunkUp.z)
            let arm = turn(towardsHip, pose.shoulder + noise.next(2))
            let elbow = shoulder + arm.scaled(0.3 * scale)
            let forearm = turn(Vector(x: -arm.x, y: -arm.y, z: -arm.z), pose.elbow + noise.next(2))
            let wrist = elbow + forearm.scaled(0.28 * scale)
            world[23 + side] = hip.point; world[11 + side] = shoulder.point; world[25 + side] = knee.point
            world[27 + side] = ankle.point; world[13 + side] = elbow.point; world[15 + side] = wrist.point
        }
        let image = (0..<33).map { _ in PoseLandmark(x: 0.5, y: 0.5, visibility: 0.95) }
        return PoseFrame(time: time, image: image, world: world)
    }

    struct Noise {
        var state: UInt64
        mutating func next(_ amplitude: Double) -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return (Double(state >> 11) / Double(1 << 53) * 2 - 1) * amplitude
        }
    }

    public static let exercises = ["back_squat", "bicep_curl", "overhead_press", "deadlift"]

    /// One synthetic recording per exercise for each of `participants`
    /// made-up people, who differ in size, tempo and range.
    public static func make(participants: Int, reps: Int = 6, seed: UInt64 = 7) -> [LabelledRecording] {
        var noise = Noise(state: seed)
        var recordings: [LabelledRecording] = []
        for person in 0..<participants {
            let scale = 0.85 + 0.3 * Double(person) / Double(max(1, participants - 1))
            let seconds = 2.0 + noise.next(0.5) + 0.5
            let range = 0.85 + noise.next(0.15)
            for exercise in exercises {
                var frames: [PoseFrame] = []
                let perRep = Int(30 * seconds)
                for index in 0..<(perRep * reps) {
                    let phase = Double(index % perRep) / Double(perRep)
                    frames.append(
                        frame(
                            pose(exercise, phase: phase, range: range), time: 1000 + Double(index) / 30, scale: scale,
                            noise: &noise))
                }
                recordings.append(
                    LabelledRecording(
                        participantCode: "SYNTH-\(person)", exerciseID: exercise, reps: reps, view: .side,
                        consentDate: Date(timeIntervalSince1970: 0), isSynthetic: true, frames: frames, motion: []))
            }
        }
        return recordings
    }
}
