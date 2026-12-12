import Foundation
import Testing
@testable import AnurjaKit

// SYNTHETIC TEST DATA. Every pose below is generated from geometry to test
// the pipeline. None of it is a recording of a person, and none of it may be
// used to train or evaluate a model.

enum SyntheticPose {
    /// A standing skeleton (y points down, metres around the hips) whose
    /// knees bend to `knee` degrees, elbows to `elbow` and trunk leans
    /// forward by `lean` degrees.
    static func frame(
        time: TimeInterval, knee: Double, elbow: Double = 170, lean: Double = 5, rightKneeOffset: Double = 0,
        visible: Bool = true
    ) -> PoseFrame {
        var world = Array(repeating: Point3(x: 0, y: 0, z: 0), count: 33)
        let leanRadians = lean * .pi / 180
        for (side, offset) in [(0, -0.1), (1, 0.1)] {
            let hip = Point3(x: offset, y: 0, z: 0)
            let shoulder = Point3(x: offset * 2, y: -0.5 * cos(leanRadians), z: 0.5 * sin(leanRadians))
            let kneePoint = Point3(x: offset, y: 0.45, z: 0)
            let elbowPoint = shoulder + Point3(x: 0, y: 0.3, z: 0)
            world[23 + side] = hip
            world[11 + side] = shoulder
            world[25 + side] = kneePoint
            world[27 + side] = bend(hip: hip, knee: kneePoint, angle: side == 1 ? knee + rightKneeOffset : knee)
            world[13 + side] = elbowPoint
            // Forearm at `elbow` degrees from the upper arm (shoulder is straight up from the elbow).
            let theta = elbow * .pi / 180
            world[15 + side] = elbowPoint + Point3(x: 0, y: -cos(theta), z: sin(theta)).scaled(0.28)
        }
        let image = (0..<33).map { _ in PoseLandmark(x: 0.5, y: 0.5, visibility: visible ? 0.95 : 0.2) }
        return PoseFrame(time: time, image: image, world: world)
    }

    /// The ankle placed so the hip-knee-ankle angle is `angle` degrees.
    static func bend(hip: Point3, knee: Point3, angle: Double) -> Point3 {
        let theta = angle * .pi / 180
        // knee→hip is straight up (0, -1, 0); rotate towards +z.
        return knee + Point3(x: 0, y: -cos(theta), z: sin(theta)).scaled(0.45)
    }

    /// A deterministic jitter in -amplitude...amplitude.
    struct Noise {
        var state: UInt64 = 42
        mutating func next(_ amplitude: Double) -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return (Double(state >> 11) / Double(1 << 53) * 2 - 1) * amplitude
        }
    }

    /// `reps` squats at 30 frames a second, each `seconds` long, going from
    /// 170° down to `bottom` and back.
    static func squats(
        reps: Int, bottom: Double = 85, seconds: Double = 2.4, start: TimeInterval = 1000, jitter: Double = 2,
        lean: Double = 10
    ) -> [PoseFrame] {
        var noise = Noise()
        var frames: [PoseFrame] = []
        // Half a second standing still first, for the body check.
        let fps = 30.0
        let still = Int(fps * 0.5)
        for index in 0..<still {
            frames.append(frame(time: start + Double(index) / fps, knee: 170 + noise.next(jitter), lean: lean))
        }
        let perRep = Int(fps * seconds)
        for rep in 0..<reps {
            for index in 0..<perRep {
                let phase = Double(index) / Double(perRep)
                let knee = 170 - (170 - bottom) * (1 - cos(2 * .pi * phase)) / 2
                let time = start + Double(still + rep * perRep + index) / fps
                frames.append(frame(time: time, knee: knee + noise.next(jitter), lean: lean))
            }
        }
        let end = frames.last?.time ?? start
        for index in 0..<still {
            frames.append(frame(time: end + Double(index + 1) / fps, knee: 170 + noise.next(jitter), lean: lean))
        }
        return frames
    }
}

@Suite("Detection: features")
struct FeatureTests {
    @Test func rightAngle() {
        let angle = FeatureExtractor.angle(Point3(x: 1, y: 0, z: 0), Point3(x: 0, y: 0, z: 0), Point3(x: 0, y: 1, z: 0))
        #expect(abs((angle ?? 0) - 90) < 1e-9)
    }

    @Test func kneeAngleAndLeanFromSkeleton() throws {
        let features = try #require(FeatureExtractor.features(SyntheticPose.frame(time: 0, knee: 95, lean: 30)))
        #expect(abs((features.angles[.leftKnee] ?? 0) - 95) < 0.5)
        #expect(abs(features.trunkLean - 30) < 0.5)
    }

    @Test func bodyCheckNeedsVisibleLandmarks() {
        #expect(FeatureExtractor.isBodyInView(SyntheticPose.frame(time: 0, knee: 170)))
        #expect(!FeatureExtractor.isBodyInView(SyntheticPose.frame(time: 0, knee: 170, visible: false)))
    }

    @Test func windowFeaturesMatchTheirNames() {
        let frames = SyntheticPose.squats(reps: 2).compactMap(FeatureExtractor.features)
        #expect(FeatureExtractor.windowFeatures(frames, motion: []).count == FeatureExtractor.featureNames.count)
    }
}

@Suite("Detection: reps")
struct RepTests {
    @Test func countsSquatsThroughJitter() {
        var segmenter = RepSegmenter(minimumRange: 40)
        for frame in SyntheticPose.squats(reps: 8, jitter: 4) {
            if let features = FeatureExtractor.features(frame), let angle = features.angle(.knee) {
                _ = segmenter.add(time: frame.time, angle: angle)
            }
        }
        #expect(segmenter.validated().count == 8)
    }

    @Test func jitterAloneIsNoRep() {
        var segmenter = RepSegmenter(minimumRange: 40)
        var noise = SyntheticPose.Noise()
        for index in 0..<600 { _ = segmenter.add(time: Double(index) / 30, angle: 170 + noise.next(8)) }
        #expect(segmenter.validated().isEmpty)
    }

    @Test func shallowMovementIsNoRep() {
        var segmenter = RepSegmenter(minimumRange: 40)
        for frame in SyntheticPose.squats(reps: 5, bottom: 150) {
            if let angle = FeatureExtractor.features(frame)?.angle(.knee) {
                _ = segmenter.add(time: frame.time, angle: angle)
            }
        }
        #expect(segmenter.validated().isEmpty)
    }
}

@Suite("Detection: session")
struct SessionTests {
    @Test func assistedSquatSet() throws {
        var session = DetectionSession(mode: .assisted, exerciseID: "back_squat", classifier: nil)
        SyntheticPose.squats(reps: 6).forEach { session.add($0) }
        let result = session.finish()
        let set = try #require(result)
        #expect(set.reps == 6)
        #expect(set.source == .camera)
        // Each phase lasts 1.2 s; tempo is timed outside the last 10° near the top.
        #expect(abs((set.tempoDownSeconds ?? 0) - 0.9) < 0.2)
        #expect(abs((set.tempoUpSeconds ?? 0) - 0.9) < 0.2)
        #expect((set.rangeOfMotionDegrees ?? 0) > 70)
        #expect(!set.cues.contains(.depth))
        #expect(set.confidence > 0.7)
    }

    @Test func shallowSquatsGetDepthCue() throws {
        var session = DetectionSession(mode: .assisted, exerciseID: "back_squat", classifier: nil)
        SyntheticPose.squats(reps: 4, bottom: 120).forEach { session.add($0) }
        let result = session.finish()
        let set = try #require(result)
        #expect(set.reps == 4)
        #expect(set.cues.contains(.depth))
    }

    @Test func noCountingBeforeTheBodyIsInView() {
        var session = DetectionSession(mode: .assisted, exerciseID: "back_squat", classifier: nil)
        for second in 0..<20 { session.add(SyntheticPose.frame(time: Double(second), knee: 170, visible: false)) }
        #expect(session.phase == .lookingForBody)
        for second in 0..<12 { session.add(SyntheticPose.frame(time: Double(20 + second), knee: 170)) }
        #expect(session.phase == .counting)
    }

    /// TEST DOUBLE: always names the squat with fixed confidence.
    struct AlwaysSquat: ExerciseClassifier {
        func classify(_ features: [Double]) -> (exerciseID: String, confidence: Double)? { ("back_squat", 0.9) }
    }

    @Test func autoModeNamesTheExerciseAndKeepsEarlyReps() throws {
        var session = DetectionSession(mode: .auto, exerciseID: nil, classifier: AlwaysSquat())
        SyntheticPose.squats(reps: 5).forEach { session.add($0) }
        let result = session.finish()
        let set = try #require(result)
        #expect(set.exerciseID == "back_squat")
        #expect(set.reps == 5)
    }

    @Test func watchMotionConfirmsReps() throws {
        var session = DetectionSession(mode: .assisted, exerciseID: "back_squat", classifier: nil)
        let frames = SyntheticPose.squats(reps: 3)
        frames.forEach { session.add($0) }
        let motion = stride(from: frames[0].time, through: frames.last!.time, by: 0.02).map { time in
            MotionSample(
                time: time, acceleration: Point3(x: 0, y: 0.3 * sin(2 * .pi * time / 2.4), z: 0),
                rotation: Point3(x: 0, y: 0, z: 0))
        }
        session.add(motion)
        let result = session.finish()
        let set = try #require(result)
        #expect(set.source == .cameraAndWatch)
        #expect(set.reps == 3)
    }
}

@Suite("Clock alignment")
struct ClockTests {
    @Test func offsetFromTheQuickestRoundTrip() {
        var clock = ClockOffset()
        // Watch is 10 s ahead; 20 ms each way.
        clock.add(.init(sent: 100, watchReceived: 110.02, watchReplied: 110.03, received: 100.05))
        // A slow, lopsided exchange that would suggest a 9.8 s offset.
        clock.add(.init(sent: 200, watchReceived: 209.9, watchReplied: 209.91, received: 200.51))
        #expect(abs((clock.offset ?? 0) - 10) < 0.01)
        #expect(abs((clock.phoneTime(500) ?? 0) - 490) < 0.01)
    }

    @Test func noOffsetBeforeAnExchange() {
        #expect(ClockOffset().offset == nil)
    }
}

@Suite("Data collection")
struct RecordingTests {
    @Test func windowsFromARecording() throws {
        let frames = SyntheticPose.squats(reps: 4)  // about 10.6 s
        let recording = LabelledRecording(
            participantCode: "P-SYNTH", exerciseID: "back_squat", reps: 4, view: .side, consentDate: Date(),
            isSynthetic: true, frames: frames, motion: [])
        let windows = recording.windows()
        #expect(windows.count == 6)
        #expect(windows.allSatisfy { $0.count == FeatureExtractor.featureNames.count })
        let decoded = try JSONDecoder().decode(LabelledRecording.self, from: JSONEncoder().encode(recording))
        #expect(decoded == recording)
    }
}
