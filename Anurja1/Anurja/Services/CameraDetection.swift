import AnurjaKit
import AVFoundation
import CoreML
import Observation
import SwiftUI
import UIKit

/// Finds the 33 body landmarks in one camera frame. The frame is not kept:
/// the estimator reads it and lets it go, and only the landmarks leave.
protocol PoseEstimator: AnyObject, Sendable {
    /// Called on the capture queue for each frame. `time` is seconds since
    /// 1970 on this device's clock.
    func process(_ buffer: CMSampleBuffer, time: TimeInterval)
    /// Results arrive on any queue.
    var onPose: (@Sendable (PoseFrame?) -> Void)? { get set }
}

/// Camera rep counting (spec 8.6): the camera, the pose estimator, the
/// watch's motion stream and the package's `DetectionSession`.
@MainActor
@Observable
final class CameraDetection: ExerciseDetectionService {
    private(set) var state: DetectionState = .idle
    private(set) var isCameraInUse = false
    private(set) var landmarks: [PoseLandmark] = []
    private(set) var liveReps = 0
    private(set) var detectedExerciseID: String?
    private(set) var confidence: Double?
    private var cameraDenied = false

    @ObservationIgnored private let estimator: (any PoseEstimator)?
    @ObservationIgnored private let classifier: (any ExerciseClassifier)?
    @ObservationIgnored private let companion: any CompanionLink
    @ObservationIgnored private var session: DetectionSession?
    @ObservationIgnored let capture = AVCaptureSession()
    @ObservationIgnored private let output = AVCaptureVideoDataOutput()
    @ObservationIgnored private let queue = DispatchQueue(label: "com.novotia.anurja.camera")
    @ObservationIgnored private var frameSink: FrameSink?
    @ObservationIgnored private var configured = false
    @ObservationIgnored private var camera: AVCaptureDevice?
    @ObservationIgnored private var governor: Task<Void, Never>?
    @ObservationIgnored private var cameraStarted = Date()
    @ObservationIgnored private var framesSinceCheck = 0
    /// Measured while the camera runs, for checking sustained detection on a
    /// device (shown in debug builds).
    private(set) var diagnostics = Diagnostics()

    struct Diagnostics: Equatable {
        var targetFramesPerSecond = 30
        var processedFramesPerSecond = 0.0
        var thermal = ProcessInfo.ThermalState.nominal
        var batteryUsedPercent: Double?
    }
    /// Data collection mode keeps the landmarks (never the video) for a
    /// labelled recording.
    @ObservationIgnored private(set) var collected: (frames: [PoseFrame], motion: [MotionSample])?

    init(estimator: (any PoseEstimator)?, classifier: (any ExerciseClassifier)?, companion: any CompanionLink) {
        self.estimator = estimator
        self.classifier = classifier
        self.companion = companion
        cameraDenied = [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video))
        estimator?.onPose = { [weak self] frame in
            Task { @MainActor in self?.receive(frame) }
        }
        companion.onMotion = { [weak self] samples in
            self?.session?.add(samples)
            self?.collected?.motion += samples
        }
    }

    var availability: DetectionAvailability {
        guard estimator != nil, AVCaptureDevice.default(for: .video) != nil else { return .unavailable }
        return cameraDenied ? .permissionDenied : .ready
    }

    /// Auto mode needs Anurja's exercise model in the app.
    var canDetectExercise: Bool { classifier != nil }

    func start(mode: DetectionMode, exerciseID: String?) {
        start(mode: mode, exerciseID: exerciseID, collecting: false)
    }

    func start(mode: DetectionMode, exerciseID: String?, collecting: Bool) {
        session = DetectionSession(mode: mode, exerciseID: exerciseID, classifier: mode == .auto ? classifier : nil)
        collected = collecting ? ([], []) : nil
        liveReps = 0
        detectedExerciseID = exerciseID
        confidence = nil
        state = .lookingForBody
        companion.startMotionStream()
        Task { await startCamera() }
    }

    func finishSet() -> DetectedSet? {
        companion.stopMotionStream()
        let result = session?.finish()
        session = nil
        state = .idle
        return result
    }

    /// Ends a data collection recording and hands back what was captured.
    func finishRecording() -> (frames: [PoseFrame], motion: [MotionSample])? {
        companion.stopMotionStream()
        defer { collected = nil }
        session = nil
        state = .idle
        stopCamera()
        return collected
    }

    func stop() {
        companion.stopMotionStream()
        session = nil
        collected = nil
        state = .idle
        stopCamera()
    }

    private func receive(_ frame: PoseFrame?) {
        guard var session else { return }
        guard let frame else {
            landmarks = []
            return
        }
        framesSinceCheck += 1
        landmarks = frame.image
        session.add(frame)
        collected?.frames.append(frame)
        self.session = session
        liveReps = session.reps
        detectedExerciseID = session.exerciseID
        confidence = session.confidence
        state =
            switch session.phase {
            case .lookingForBody: .lookingForBody
            case .bodyDetected: .bodyDetected
            case .counting: .counting
            }
    }

    // MARK: Camera

    private func startCamera() async {
        guard let estimator else { return }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        cameraDenied = AVCaptureDevice.authorizationStatus(for: .video) != .authorized
        guard !cameraDenied else { return }
        if !configured {
            configure(estimator)
            configured = true
        }
        // AVCaptureSession is used only on `queue` from here on.
        nonisolated(unsafe) let capture = capture
        await withCheckedContinuation { continuation in
            queue.async {
                capture.startRunning()
                continuation.resume()
            }
        }
        isCameraInUse = capture.isRunning
        if isCameraInUse { startGovernor() }
    }

    /// Every 10 seconds: measure the processed frame rate, read the thermal
    /// state and battery, and set the camera's frame rate to match.
    private func startGovernor() {
        governor?.cancel()
        cameraStarted = Date()
        framesSinceCheck = 0
        UIDevice.current.isBatteryMonitoringEnabled = true
        let startBattery = UIDevice.current.batteryLevel
        governor = Task { @MainActor in
            var last = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                let now = Date()
                let thermal = ProcessInfo.processInfo.thermalState
                diagnostics.processedFramesPerSecond = Double(framesSinceCheck) / now.timeIntervalSince(last)
                diagnostics.thermal = thermal
                let battery = UIDevice.current.batteryLevel
                diagnostics.batteryUsedPercent =
                    startBattery >= 0 && battery >= 0 ? Double(startBattery - battery) * 100 : nil
                framesSinceCheck = 0
                last = now
                let level = CameraFrameRate.Thermal(rawValue: thermal.rawValue) ?? .critical
                setFrameRate(CameraFrameRate.target(thermal: level, runningFor: now.timeIntervalSince(cameraStarted)))
            }
        }
    }

    private func setFrameRate(_ fps: Int) {
        guard fps != diagnostics.targetFramesPerSecond, let camera else { return }
        diagnostics.targetFramesPerSecond = fps
        nonisolated(unsafe) let device = camera
        queue.async {
            guard (try? device.lockForConfiguration()) != nil else { return }
            device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: CMTimeScale(fps))
            device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: CMTimeScale(fps))
            device.unlockForConfiguration()
        }
    }

    private func stopCamera() {
        governor?.cancel()
        governor = nil
        UIDevice.current.isBatteryMonitoringEnabled = false
        nonisolated(unsafe) let capture = capture
        queue.async { capture.stopRunning() }
        isCameraInUse = false
        landmarks = []
    }

    /// The back camera at 30 frames a second, portrait. Late frames are
    /// dropped rather than queued, which keeps heat and battery down.
    private func configure(_ estimator: any PoseEstimator) {
        capture.beginConfiguration()
        capture.sessionPreset = .hd1280x720
        if let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video),
            let input = try? AVCaptureDeviceInput(device: camera), capture.canAddInput(input) {
            capture.addInput(input)
            self.camera = camera
            if (try? camera.lockForConfiguration()) != nil {
                camera.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
                camera.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
                camera.unlockForConfiguration()
            }
        }
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        let sink = FrameSink(estimator: estimator)
        frameSink = sink
        output.setSampleBufferDelegate(sink, queue: queue)
        if capture.canAddOutput(output) { capture.addOutput(output) }
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        capture.commitConfiguration()
    }
}

/// Receives frames on the capture queue and passes each one straight to
/// the estimator.
private final class FrameSink: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let estimator: any PoseEstimator
    /// Host clock (seconds since boot) to seconds since 1970.
    private let bootTime = Date().timeIntervalSince1970 - ProcessInfo.processInfo.systemUptime

    init(estimator: any PoseEstimator) {
        self.estimator = estimator
    }

    func captureOutput(
        _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection
    ) {
        let time = bootTime + CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        estimator.process(sampleBuffer, time: time)
    }
}

/// The live camera image behind the pose overlay, so the athlete can frame
/// themselves. Nothing is recorded from it.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override static var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        /// `layerClass` makes the view's layer a preview layer.
        var previewLayer: AVCaptureVideoPreviewLayer { unsafeDowncast(layer, to: AVCaptureVideoPreviewLayer.self) }
    }
}

/// Anurja's exercise classifier, a Core ML model trained with
/// AnurjaModelTrainer from consented, labelled recordings. Nil when no
/// trained model is in the app, and then auto mode is not offered.
final class CoreMLExerciseClassifier: ExerciseClassifier, @unchecked Sendable {
    static let modelName = "AnurjaExerciseClassifier"
    private let model: MLModel
    private let labelName: String
    private let probabilitiesName: String?

    init?(bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: Self.modelName, withExtension: "mlmodelc"),
            let model = try? MLModel(contentsOf: url),
            let label = model.modelDescription.predictedFeatureName
        else { return nil }
        self.model = model
        labelName = label
        probabilitiesName = model.modelDescription.predictedProbabilitiesName
    }

    func classify(_ features: [Double]) -> (exerciseID: String, confidence: Double)? {
        let values = Dictionary(
            uniqueKeysWithValues: zip(FeatureExtractor.featureNames, features.map { MLFeatureValue(double: $0) }))
        guard let input = try? MLDictionaryFeatureProvider(dictionary: values),
            let output = try? model.prediction(from: input),
            let label = output.featureValue(for: labelName)?.stringValue
        else { return nil }
        let probability = probabilitiesName.flatMap {
            output.featureValue(for: $0)?.dictionaryValue[label]?.doubleValue
        }
        return (label, probability ?? 0)
    }
}
