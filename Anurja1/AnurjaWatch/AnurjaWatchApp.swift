import AnurjaKit
import Observation
import SwiftUI
import WatchKit
import WidgetKit

@MainActor
@Observable
final class WatchModel {
    private(set) var glance: GlanceSnapshot?
    private(set) var session: ProgramSession?
    private(set) var heartRate: Double?
    let live = LiveWorkout()
    private let link: any WatchCompanionLink
    private let health: any HealthDataProvider
    private let store: any GlanceStore
    private var motion: MotionStreamer?

    init(
        link: (any WatchCompanionLink)? = nil, health: any HealthDataProvider = HealthKitProvider(),
        store: any GlanceStore = AppGroupGlanceStore()
    ) {
        let link = link ?? WatchPhoneLink()
        self.link = link
        self.health = health
        self.store = store
        glance = store.load()
        link.onGlance = { [weak self] snapshot, session in
            self?.glance = snapshot
            self?.session = session
            self?.store.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
        link.onMotionStreamRequest = { [weak self] streaming in
            guard let self else { return }
            if streaming {
                let streamer = self.motion ?? MotionStreamer { [weak self] samples in self?.link.send(samples) }
                self.motion = streamer
                streamer.start()
            } else {
                self.motion?.stop()
            }
        }
        link.activate()
    }

    func log(_ set: LoggedSet) {
        link.send(set)
        WKInterfaceDevice.current().play(.success)
    }

    /// Starts the live session only while a phone session is running, so
    /// the watch never records a workout of its own.
    func startLiveSession() async {
        guard session != nil else { return }
        await live.start()
    }

    func endLiveSession() async {
        if let vitals = await live.end() { link.send(vitals) }
    }

    func refreshHeartRate() async {
        let now = Date()
        heartRate = await health.samples(.heartRate, from: now.addingTimeInterval(-120), to: now).last?.value
    }
}

@main
struct AnurjaWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            NavigationStack { WatchHomeView() }
                .environment(model)
        }
    }
}

struct WatchHomeView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        List {
            Section {
                if let score = model.glance?.readinessScore, let band = model.glance?.readinessBand {
                    VStack(alignment: .leading) {
                        Text("Readiness").font(.caption2)
                        Text("\(score)").font(.system(size: 34, weight: .bold, design: .rounded))
                        Text(band.watchLabel).font(.caption)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    Text("Open Anurja on your iPhone to see readiness.").font(.footnote)
                }
            }
            Section {
                NavigationLink {
                    WatchWorkoutView(session: model.session)
                } label: {
                    Label(model.session?.name ?? String(localized: "Start a workout"), systemImage: "play.fill")
                }
            }
        }
        .navigationTitle("Anurja")
    }
}

struct WatchWorkoutView: View {
    @Environment(WatchModel.self) private var model
    var session: ProgramSession?
    @State private var start = Date()
    @State private var index = 0
    @State private var reps = 8.0
    @State private var logged: [String: Int] = [:]
    @State private var restEnds: Date?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ScrollView {
                VStack(spacing: 8) {
                    HStack {
                        Text(Self.elapsed(from: start, to: context.date)).font(.title3.monospacedDigit())
                        Spacer()
                        Label(liveHeartRate.map { "\(Int($0))" } ?? "--", systemImage: "heart.fill")
                            .foregroundStyle(.red)
                            .accessibilityLabel(
                                Text(
                                    liveHeartRate.map { String(localized: "Heart rate \(Int($0))") }
                                        ?? String(localized: "Heart rate not available")))
                    }
                    if let item = current {
                        Text(item.exercise?.name ?? item.exerciseID).font(.headline).multilineTextAlignment(.center)
                        Text("Set \((logged[item.exerciseID] ?? 0) + 1) of \(item.sets)").font(.caption)
                    }
                    if current == nil {
                        Text("Start a session on your iPhone to log sets from your watch.").font(.footnote)
                            .multilineTextAlignment(.center)
                    } else if let restEnds, restEnds > context.date {
                        Text(timerInterval: context.date...restEnds, countsDown: true).font(.title2.monospacedDigit())
                            .foregroundStyle(.green)
                        Button("Skip rest") { self.restEnds = nil }
                    } else {
                        Text("\(Int(reps))")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .focusable()
                            .digitalCrownRotation(
                                $reps, from: 0, through: 100, by: 1, sensitivity: .medium, isContinuous: false,
                                isHapticFeedbackEnabled: true
                            )
                            .accessibilityLabel(Text("\(Int(reps)) reps. Turn the Digital Crown to change."))
                        Button("Log set") { logSet() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .onChange(of: restEnds.map { $0 <= context.date } ?? false) { _, finished in
                if finished {
                    WKInterfaceDevice.current().play(.notification)
                    restEnds = nil
                }
            }
        }
        .navigationTitle(session?.name ?? String(localized: "Workout"))
        .task {
            await model.refreshHeartRate()
            await model.startLiveSession()
        }
        .onDisappear {
            Task { await model.endLiveSession() }
        }
    }

    private var liveHeartRate: Double? { model.live.heartRate ?? model.heartRate }

    private var current: Prescription? {
        guard let items = session?.items, items.indices.contains(index) else { return nil }
        return items[index]
    }

    private func logSet() {
        guard let item = current else { return }
        model.log(LoggedSet(exerciseID: item.exerciseID, reps: Int(reps), source: .manual))
        logged[item.exerciseID, default: 0] += 1
        if item.restSeconds > 0 { restEnds = Date().addingTimeInterval(TimeInterval(item.restSeconds)) }
        if (logged[item.exerciseID] ?? 0) >= item.sets, let count = session?.items.count, index < count - 1 {
            index += 1
        }
    }

    static func elapsed(from start: Date, to now: Date) -> String {
        let total = Int(now.timeIntervalSince(start))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

extension ReadinessBand {
    var watchLabel: String {
        switch self {
        case .green: String(localized: "Good to go")
        case .amber: String(localized: "Normal day")
        case .red: String(localized: "Take it easier")
        }
    }
}

#if DEBUG
#Preview("Watch home") {
    NavigationStack { WatchHomeView() }.environment(WatchModel())
}

#Preview("Watch workout (sample session)") {
    NavigationStack { WatchWorkoutView(session: ProgramLibrary.all[0].sessions[0]) }.environment(WatchModel())
}
#endif
