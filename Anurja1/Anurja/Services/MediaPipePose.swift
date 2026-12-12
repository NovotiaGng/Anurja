import AnurjaKit
import AVFoundation
import Foundation

/// The pose estimator the app uses: MediaPipe Pose Landmarker when the
/// MediaPipeTasksVision pod and the bundled model are present, otherwise
/// none, and camera counting says it is not available.
func makePoseEstimator() -> (any PoseEstimator)? {
    #if canImport(MediaPipeTasksVision)
    MediaPipePoseEstimator()
    #else
    nil
    #endif
}

#if canImport(MediaPipeTasksVision)
import MediaPipeTasksVision

/// MediaPipe Pose Landmarker in live-stream mode (spec 8.6 step 1), one
/// person: the most prominent in the frame, so in a shared gym only the
/// athlete in front of the camera is tracked. Each frame is wrapped, passed
/// to MediaPipe and released; nothing keeps the image.
final class MediaPipePoseEstimator: NSObject, PoseEstimator, PoseLandmarkerLiveStreamDelegate, @unchecked Sendable {
    static let modelName = "pose_landmarker_lite"
    var onPose: (@Sendable (PoseFrame?) -> Void)?
    private var landmarker: PoseLandmarker?

    init?(bundle: Bundle = .main) {
        guard let path = bundle.path(forResource: Self.modelName, ofType: "task") else { return nil }
        super.init()
        let options = PoseLandmarkerOptions()
        options.baseOptions.modelAssetPath = path
        options.runningMode = .liveStream
        options.numPoses = 1
        options.minPoseDetectionConfidence = 0.5
        options.minPosePresenceConfidence = 0.5
        options.minTrackingConfidence = 0.5
        options.poseLandmarkerLiveStreamDelegate = self
        guard let landmarker = try? PoseLandmarker(options: options) else { return nil }
        self.landmarker = landmarker
    }

    func process(_ buffer: CMSampleBuffer, time: TimeInterval) {
        guard let landmarker, let image = try? MPImage(sampleBuffer: buffer) else { return }
        try? landmarker.detectAsync(image: image, timestampInMilliseconds: Int(time * 1000))
    }

    func poseLandmarker(
        _ poseLandmarker: PoseLandmarker, didFinishDetection result: PoseLandmarkerResult?,
        timestampInMilliseconds: Int, error: Error?
    ) {
        guard let result, let image = result.landmarks.first, let world = result.worldLandmarks.first,
            image.count == 33, world.count == 33
        else {
            onPose?(nil)
            return
        }
        let frame = PoseFrame(
            time: Double(timestampInMilliseconds) / 1000,
            image: image.map {
                PoseLandmark(x: Double($0.x), y: Double($0.y), visibility: $0.visibility?.doubleValue ?? 0)
            },
            world: world.map { Point3(x: Double($0.x), y: Double($0.y), z: Double($0.z)) })
        onPose?(frame)
    }
}
#endif
