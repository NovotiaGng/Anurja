import AVFoundation
import SwiftUI
import UIKit

enum BodyJoint: String, CaseIterable, Hashable {
    case nose, neck
    case leftShoulder, rightShoulder
    case leftElbow, rightElbow
    case leftWrist, rightWrist
    case leftHip, rightHip
    case leftKnee, rightKnee
    case leftAnkle, rightAnkle
}

struct CameraPreview: UIViewRepresentable {
    var session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewHost {
        let view = PreviewHost()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        apply(connection: view.previewLayer.connection)
        return view
    }

    func updateUIView(_ uiView: PreviewHost, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        apply(connection: uiView.previewLayer.connection)
    }

    private func apply(connection: AVCaptureConnection?) {
        guard let connection else { return }
        if connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
    }
}

final class PreviewHost: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

struct FormReport {
    var good: [String] = []
    var improve: [String] = []
}

struct FormSummaryView: View {
    var reps: Int
    var report: FormReport
    var done: () -> Void

    var body: some View {
        ZStack {
            Color.cream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Nice work!")
                        .scaledFont(size: 26, weight: .bold)
                    Text("^[\(reps) rep](inflect: true) logged.")
                        .scaledFont(size: 15)
                        .foregroundStyle(Color.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    section("What you did well", items: report.good, symbol: "checkmark.circle.fill", tint: .forest)
                    section("How to improve your form", items: report.improve, symbol: "arrow.up.right.circle.fill", tint: .terracotta)
                    PrimaryButton(title: "Done", symbol: "checkmark", action: done)
                }
                .padding(20)
            }
        }
    }

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, items: [String], symbol: String, tint: Color) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .scaledFont(size: 17, weight: .bold)
                ForEach(items, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: symbol)
                            .foregroundStyle(tint)
                            .accessibilityHidden(true)
                        Text(item)
                            .scaledFont(size: 15)
                            .foregroundStyle(Color.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .anurjaCard()
        }
    }
}

struct CoachScreen: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var manualReps = 0
    @State private var showFinish = false
    @State private var savedReps = 0
    private let exercise: ExerciseKind

    init(exercise: ExerciseKind) {
        self.exercise = exercise
    }

    private var detection: any ExerciseDetectionService { state.detection }
    private var detecting: Bool { detection.availability == .ready }
    private var reps: Int { detecting ? detection.reps : manualReps }

    var body: some View {
        ZStack {
            Color.cream.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.ink)
                            .frame(width: 44, height: 44)
                            .background(Color.white, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Close"))
                    Spacer()
                    Text(exercise.title)
                        .scaledFont(size: 19, weight: .bold)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        guide
                        if detecting {
                            live
                        } else {
                            unavailableNotice
                        }
                        counter
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .onAppear { detection.start(exercise: exercise) }
        .onDisappear { detection.stop() }
        .sheet(isPresented: $showFinish, onDismiss: { dismiss() }) {
            FormSummaryView(reps: savedReps, report: FormReport()) { showFinish = false }
        }
    }

    /// How the exercise looks, with its cues.
    private var guide: some View {
        VStack(alignment: .leading, spacing: 12) {
            StickFigure(exercise: exercise)
                .frame(maxWidth: .infinity)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.sand, lineWidth: 1))
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(exercise.cues.enumerated()), id: \.offset) { index, cue in
                    HStack(spacing: 10) {
                        Text(index + 1, format: .number)
                            .scaledFont(size: 12, weight: .bold)
                            .foregroundStyle(Color.white)
                            .frame(width: 28, height: 28)
                            .background(Color.terracotta, in: Circle())
                        Text(cue)
                            .scaledFont(size: 15)
                            .foregroundStyle(Color.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
            }
            .anurjaCard()
        }
    }

    private var live: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color(hex: 0x2E3A33))
            SkeletonOverlay(joints: detection.joints)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .allowsHitTesting(false)
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Form check"))
    }

    private var unavailableNotice: some View {
        Text(detection.availability == .permissionDenied
             ? "Camera access is off. You can turn it on in Settings. Video stays on your device."
             : "Camera detection is not available yet. Count your reps and enter them below.")
            .scaledFont(size: 14)
            .foregroundStyle(Color.forest)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .anurjaCard()
    }

    private var counter: some View {
        HStack(alignment: .center) {
            if detecting {
                VStack(alignment: .leading, spacing: 2) {
                    Text(reps, format: .number)
                        .scaledFont(size: 28, weight: .bold)
                    Text("reps")
                        .scaledFont(size: 13)
                        .foregroundStyle(Color.muted)
                }
            } else {
                Stepper(value: $manualReps, in: 0...200) {
                    Text("^[\(manualReps) rep](inflect: true)")
                        .scaledFont(size: 20, weight: .bold)
                }
            }
            Spacer(minLength: 12)
            Button(action: finish) {
                HStack(spacing: 8) {
                    Text("Finish set")
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Color.white)
                .padding(.horizontal, 16)
                .frame(minHeight: 46)
                .background(Color.terracotta, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(reps == 0)
        }
        .anurjaCard()
    }

    private func finish() {
        detection.stop()
        savedReps = reps
        state.addSession(exercise: exercise, reps: reps)
        showFinish = true
    }

    private func close() {
        detection.stop()
        dismiss()
    }
}

struct StickFigure: View {
    var exercise: ExerciseKind
    var stroke: Color = .forest
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let elapsed = timeline.date.timeIntervalSinceReferenceDate
            let progress = reduceMotion ? 0.5 : (1 - cos(2 * Double.pi * elapsed / 3.2)) / 2
            Canvas { context, size in
                drawStick(exercise: exercise, progress: progress, color: stroke, context: context, size: size)
            }
        }
        .frame(height: 260)
        .accessibilityLabel(Text("Exercise demonstration"))
    }
}

struct SkeletonOverlay: View {
    var joints: [BodyJoint: CGPoint]
    /// Checkpoint result per joint: green when hit, red when missed.
    var status: [BodyJoint: Bool] = [:]
    private let links: [(BodyJoint, BodyJoint)] = [
        (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
        (.neck, .nose), (.neck, .leftShoulder), (.neck, .rightShoulder)
    ]

    var body: some View {
        Canvas { context, size in
            for link in links {
                guard let start = joints[link.0], let end = joints[link.1] else { continue }
                var path = Path()
                path.move(to: CGPoint(x: start.x * size.width, y: start.y * size.height))
                path.addLine(to: CGPoint(x: end.x * size.width, y: end.y * size.height))
                context.stroke(path, with: .color(.cream), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            for (joint, point) in joints {
                let color: Color = switch status[joint] {
                case true?: .green
                case false?: .red
                case nil: .terracotta
                }
                let radius: CGFloat = status[joint] == nil ? 4 : 6
                let rect = CGRect(x: point.x * size.width - radius, y: point.y * size.height - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
    }
}

private func drawStick(exercise: ExerciseKind, progress: Double, color: Color, context: GraphicsContext, size: CGSize) {
    let model = figure(for: exercise, progress: progress)
    func map(_ point: CGPoint) -> CGPoint {
        let scaleX = size.width / 200
        let scaleY = size.height / 250
        return CGPoint(x: (100 + point.x * 50) * scaleX, y: (230 - point.y * 50) * scaleY)
    }
    var ground = Path()
    ground.move(to: CGPoint(x: 16, y: map(.zero).y))
    ground.addLine(to: CGPoint(x: size.width - 16, y: map(.zero).y))
    context.stroke(ground, with: .color(.sand), lineWidth: 3)
    for prop in model.props {
        var path = Path()
        path.move(to: map(prop.0))
        path.addLine(to: map(prop.1))
        context.stroke(path, with: .color(.sand), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    }
    for segment in model.segments {
        var path = Path()
        path.move(to: map(segment.0))
        path.addLine(to: map(segment.1))
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        let end = map(segment.1)
        context.fill(Path(ellipseIn: CGRect(x: end.x - 4.5, y: end.y - 4.5, width: 9, height: 9)), with: .color(.terracotta))
    }
    let head = map(model.head)
    let radius = min(size.width, size.height) * 0.055
    context.stroke(
        Path(ellipseIn: CGRect(x: head.x - radius, y: head.y - radius, width: radius * 2, height: radius * 2)),
        with: .color(color),
        lineWidth: 6
    )
}

private typealias Figure = (segments: [(CGPoint, CGPoint)], head: CGPoint, props: [(CGPoint, CGPoint)])

private func figure(for exercise: ExerciseKind, progress: Double) -> Figure {
    switch exercise {
    case .squat:
        let model = squatFigure(progress)
        return (model.segments, model.head, [])
    case .chairStand:
        let model = squatFigure(progress * 0.8)
        let chair: [(CGPoint, CGPoint)] = [
            (CGPoint(x: -1.25, y: 1.1), CGPoint(x: -0.4, y: 1.1)),
            (CGPoint(x: -1.25, y: 1.1), CGPoint(x: -1.25, y: 0)),
            (CGPoint(x: -0.45, y: 1.1), CGPoint(x: -0.45, y: 0)),
            (CGPoint(x: -1.25, y: 1.1), CGPoint(x: -1.25, y: 2.3))
        ]
        return (model.segments, model.head, chair)
    case .lunge:
        return lungeFigure(progress)
    case .wallPushup:
        return wallPushupFigure(progress)
    case .march:
        return marchFigure(progress)
    case .lateralRaise:
        return lateralRaiseFigure(progress)
    case .curl, .press:
        let model = frontFigure(progress, press: exercise == .press)
        return (model.segments, model.head, [])
    }
}

private func lerpPoint(_ start: CGPoint, _ end: CGPoint, _ progress: Double) -> CGPoint {
    CGPoint(x: lerp(start.x, end.x, progress), y: lerp(start.y, end.y, progress))
}

private func lungeFigure(_ progress: Double) -> Figure {
    let frontFoot = CGPoint(x: 0.75, y: 0)
    let backFoot = CGPoint(x: -0.85, y: 0)
    let hip = lerpPoint(CGPoint(x: 0, y: 1.95), CGPoint(x: 0, y: 1.4), progress)
    let frontKnee = lerpPoint(CGPoint(x: 0.4, y: 1.0), CGPoint(x: 0.78, y: 0.8), progress)
    let backKnee = lerpPoint(CGPoint(x: -0.42, y: 1.0), CGPoint(x: -0.6, y: 0.4), progress)
    let shoulder = CGPoint(x: hip.x + 0.05, y: hip.y + 1.1)
    let hand = CGPoint(x: shoulder.x + 0.1, y: shoulder.y - 0.85)
    return (
        [(frontFoot, frontKnee), (frontKnee, hip), (backFoot, backKnee), (backKnee, hip), (hip, shoulder), (shoulder, hand)],
        CGPoint(x: shoulder.x + 0.05, y: shoulder.y + 0.4),
        []
    )
}

private func wallPushupFigure(_ progress: Double) -> Figure {
    let feet = CGPoint(x: -0.9, y: 0)
    let hands = CGPoint(x: 1.35, y: 2.6)
    let shoulder = lerpPoint(CGPoint(x: 0.45, y: 2.75), CGPoint(x: 0.9, y: 2.55), progress)
    let hip = CGPoint(x: (feet.x + shoulder.x) / 2, y: (feet.y + shoulder.y) / 2)
    let elbow = lerpPoint(CGPoint(x: 0.9, y: 2.68), CGPoint(x: 1.05, y: 2.15), progress)
    let dx = shoulder.x - feet.x
    let dy = shoulder.y - feet.y
    let length = sqrt(dx * dx + dy * dy)
    let head = CGPoint(x: shoulder.x + dx / length * 0.4, y: shoulder.y + dy / length * 0.4)
    return (
        [(feet, hip), (hip, shoulder), (shoulder, elbow), (elbow, hands)],
        head,
        [(CGPoint(x: 1.5, y: 0), CGPoint(x: 1.5, y: 4.2))]
    )
}

private func marchFigure(_ progress: Double) -> Figure {
    let hipLeft = CGPoint(x: -0.25, y: 1.7)
    let hipRight = CGPoint(x: 0.25, y: 1.7)
    let kneeLeft = lerpPoint(CGPoint(x: -0.28, y: 0.85), CGPoint(x: -0.3, y: 1.75), progress)
    let footLeft = lerpPoint(CGPoint(x: -0.3, y: 0), CGPoint(x: -0.35, y: 0.9), progress)
    let segments: [(CGPoint, CGPoint)] = [
        (CGPoint(x: -0.5, y: 3), CGPoint(x: 0.5, y: 3)),
        (CGPoint(x: 0, y: 3), CGPoint(x: 0, y: 1.7)),
        (hipLeft, hipRight),
        (hipLeft, kneeLeft), (kneeLeft, footLeft),
        (hipRight, CGPoint(x: 0.28, y: 0.85)), (CGPoint(x: 0.28, y: 0.85), CGPoint(x: 0.3, y: 0)),
        (CGPoint(x: -0.5, y: 3), CGPoint(x: -0.7, y: 2.2)), (CGPoint(x: 0.5, y: 3), CGPoint(x: 0.7, y: 2.2))
    ]
    return (segments, CGPoint(x: 0, y: 3.5), [])
}

private func lateralRaiseFigure(_ progress: Double) -> Figure {
    var segments: [(CGPoint, CGPoint)] = [
        (CGPoint(x: -0.5, y: 3), CGPoint(x: 0.5, y: 3)),
        (CGPoint(x: 0, y: 3), CGPoint(x: 0, y: 1.6)),
        (CGPoint(x: 0, y: 1.6), CGPoint(x: -0.3, y: 0)),
        (CGPoint(x: 0, y: 1.6), CGPoint(x: 0.3, y: 0))
    ]
    let raise = lerp(12, 88, progress) * Double.pi / 180
    for side in [-1.0, 1.0] {
        let shoulder = CGPoint(x: 0.5 * side, y: 3)
        let elbow = CGPoint(x: shoulder.x + side * 0.7 * sin(raise), y: shoulder.y - 0.7 * cos(raise))
        let wrist = CGPoint(x: shoulder.x + side * 1.35 * sin(raise), y: shoulder.y - 1.35 * cos(raise))
        segments.append((shoulder, elbow))
        segments.append((elbow, wrist))
    }
    return (segments, CGPoint(x: 0, y: 3.5), [])
}

private func squatFigure(_ progress: Double) -> (segments: [(CGPoint, CGPoint)], head: CGPoint) {
    let shin = 35 * progress * .pi / 180
    let thigh = 75 * progress * .pi / 180
    let torso = 40 * progress * .pi / 180
    let arm = 85 * progress * .pi / 180
    let ankle = CGPoint(x: -0.1, y: 0)
    let knee = CGPoint(x: ankle.x + sin(shin), y: cos(shin))
    let hip = CGPoint(x: knee.x - sin(thigh), y: knee.y + cos(thigh))
    let shoulder = CGPoint(x: hip.x + 1.1 * sin(torso), y: hip.y + 1.1 * cos(torso))
    let hand = CGPoint(x: shoulder.x + 0.8 * sin(arm), y: shoulder.y - 0.8 * cos(arm))
    let head = CGPoint(x: shoulder.x + 0.4 * sin(torso), y: shoulder.y + 0.4 * cos(torso))
    return ([(ankle, knee), (knee, hip), (hip, shoulder), (shoulder, hand)], head)
}

private func frontFigure(_ progress: Double, press: Bool) -> (segments: [(CGPoint, CGPoint)], head: CGPoint) {
    var segments: [(CGPoint, CGPoint)] = [
        (CGPoint(x: -0.5, y: 3), CGPoint(x: 0.5, y: 3)),
        (CGPoint(x: 0, y: 3), CGPoint(x: 0, y: 1.6)),
        (CGPoint(x: 0, y: 1.6), CGPoint(x: -0.3, y: 0)),
        (CGPoint(x: 0, y: 1.6), CGPoint(x: 0.3, y: 0))
    ]
    for side in [-1.0, 1.0] {
        let shoulder = CGPoint(x: 0.5 * side, y: 3)
        if press {
            let elbow = CGPoint(
                x: lerp(shoulder.x + 0.6 * side, shoulder.x + 0.25 * side, progress),
                y: lerp(2.7, 4, progress)
            )
            let wrist = CGPoint(
                x: lerp(shoulder.x + 0.6 * side, shoulder.x + 0.15 * side, progress),
                y: lerp(3.7, 5, progress)
            )
            segments.append((shoulder, elbow))
            segments.append((elbow, wrist))
        } else {
            let curl = 140 * progress * .pi / 180
            let elbow = CGPoint(x: shoulder.x + 0.1 * side, y: 2)
            let wrist = CGPoint(x: elbow.x - side * 0.3 * sin(curl), y: elbow.y - cos(curl))
            segments.append((shoulder, elbow))
            segments.append((elbow, wrist))
        }
    }
    return (segments, CGPoint(x: 0, y: 3.5))
}

private func lerp(_ start: Double, _ end: Double, _ progress: Double) -> Double {
    start + (end - start) * progress
}

#Preview("Coach") {
    CoachScreen(exercise: .squat)
        .environmentObject(PreviewData.state())
}

#Preview("Form summary") {
    // Preview data only.
    FormSummaryView(
        reps: 8,
        report: FormReport(good: ["Full depth on every rep"], improve: ["Keep your chest up at the bottom"])
    ) {}
}
