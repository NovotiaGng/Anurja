import AnurjaKit
import Foundation
import HealthKit
import Observation

/// A live HealthKit workout session on the watch (spec 9.1, 10.4 step 1):
/// heart rate and energy keep recording with the screen off. The phone keeps
/// the workout record and writes the one Health workout, so this session's
/// own workout is discarded after its readings are sent to the phone.
@MainActor
@Observable
final class LiveWorkout: NSObject {
    private(set) var heartRate: Double?
    private(set) var activeEnergy: Double = 0
    private(set) var isRunning = false
    private(set) var failed = false

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    @ObservationIgnored private var points: [HeartRatePoint] = []
    @ObservationIgnored private var started = Date()

    func start(activity: HKWorkoutActivityType = .traditionalStrengthTraining) async {
        guard !isRunning, HKHealthStore.isHealthDataAvailable() else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activity
        configuration.locationType = .indoor
        do {
            try await store.requestAuthorization(
                toShare: [HKObjectType.workoutType()],
                read: [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)])
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            builder.delegate = self
            self.session = session
            self.builder = builder
            started = Date()
            points = []
            session.startActivity(with: started)
            try await builder.beginCollection(at: started)
            isRunning = true
            failed = false
        } catch {
            failed = true
            session = nil
            builder = nil
        }
    }

    /// Ends the session and returns what it measured, for the phone.
    func end() async -> SessionVitals? {
        guard isRunning, let session, let builder else { return nil }
        let ended = Date()
        session.end()
        try? await builder.endCollection(at: ended)
        builder.discardWorkout()
        isRunning = false
        self.session = nil
        self.builder = nil
        return SessionVitals(
            start: started, end: ended, heartRate: points,
            activeEnergyKilocalories: activeEnergy > 0 ? activeEnergy : nil)
    }

    fileprivate func collected(heartRate: Double?, at date: Date, energy: Double?) {
        if let heartRate {
            self.heartRate = heartRate
            points.append(HeartRatePoint(date: date, bpm: heartRate))
        }
        if let energy { activeEnergy = energy }
    }
}

extension LiveWorkout: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        let heartRateType = HKQuantityType(.heartRate)
        let energyType = HKQuantityType(.activeEnergyBurned)
        let bpm =
            collectedTypes.contains(heartRateType)
            ? workoutBuilder.statistics(for: heartRateType)?.mostRecentQuantity()?.doubleValue(
                for: .count().unitDivided(by: .minute()))
            : nil
        let energy =
            collectedTypes.contains(energyType)
            ? workoutBuilder.statistics(for: energyType)?.sumQuantity()?.doubleValue(for: .kilocalorie())
            : nil
        let now = Date()
        Task { @MainActor in self.collected(heartRate: bpm, at: now, energy: energy) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
