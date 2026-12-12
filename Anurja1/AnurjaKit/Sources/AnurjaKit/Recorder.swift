import Foundation
import Observation

/// What a workout is meant to be before it starts (spec 10.1, "Start").
public struct WorkoutPlan: Hashable, Sendable {
    public var title: String
    public var sportID: String?
    public var trainingType: TrainingType?
    public var event: String?
    public var sessionType: SessionType
    public var isPlanned: Bool
    public var mode: LoggingMode
    public var items: [Prescription]

    public init(
        title: String, sportID: String? = nil, trainingType: TrainingType? = nil, event: String? = nil,
        sessionType: SessionType, isPlanned: Bool, mode: LoggingMode, items: [Prescription] = []
    ) {
        self.title = title
        self.sportID = sportID
        self.trainingType = trainingType
        self.event = event
        self.sessionType = sessionType
        self.isPlanned = isPlanned
        self.mode = mode
        self.items = items
    }

    public init(session: ProgramSession) {
        self.init(
            title: session.name, trainingType: session.trainingType,
            sessionType: session.trainingType == .mobility || session.trainingType == .mindBody ? .recovery : .strength,
            isPlanned: true, mode: session.trainingType.loggingMode, items: session.items)
    }

    /// "Copy last session": the same exercises with the sets that were done.
    public init(repeating workout: Workout) {
        var order: [String] = []
        var counts: [String: Int] = [:]
        var reps: [String: Int] = [:]
        for set in workout.sets {
            if counts[set.exerciseID] == nil { order.append(set.exerciseID) }
            counts[set.exerciseID, default: 0] += 1
            reps[set.exerciseID] = set.reps
        }
        self.init(
            title: workout.title, sportID: workout.sportID, trainingType: workout.trainingType, event: workout.event,
            sessionType: workout.sessionType, isPlanned: false, mode: workout.mode,
            items: order.map { Prescription($0, sets: counts[$0] ?? 1, reps: String(reps[$0] ?? 0)) })
    }
}

public struct PlannedVersusDone: Hashable, Identifiable, Sendable {
    public var id: String { exerciseID }
    public let exerciseID: String
    public let plannedSets: Int
    public let doneSets: Int
}

/// The live workout (spec 10.1, "Record"): elapsed time with pause and
/// resume, sets, laps, rounds, attempts and match details.
@MainActor
@Observable
public final class WorkoutRecorder {
    public let id: UUID
    public let plan: WorkoutPlan
    public let start: Date
    public private(set) var pausedAt: Date?
    private var pausedTotal: TimeInterval = 0
    private var lastSplitAt: Date

    public var sets: [LoggedSet] = []
    public var attempts: [Attempt] = []
    public var splits: [Split] = []
    public var match = MatchRecord()
    public var poolLengthMetres: Double = 25
    public var stroke: SwimStroke = .freestyle
    public var distanceMetres: Double?
    public var currentIndex = 0
    public private(set) var restEndsAt: Date?

    public init(plan: WorkoutPlan, now: Date = Date(), id: UUID = UUID()) {
        self.id = id
        self.plan = plan
        self.start = now
        self.lastSplitAt = now
    }

    public var isPaused: Bool { pausedAt != nil }

    public func elapsed(at now: Date) -> TimeInterval {
        let end = pausedAt ?? now
        return max(0, end.timeIntervalSince(start) - pausedTotal)
    }

    public func pause(at now: Date = Date()) {
        guard pausedAt == nil else { return }
        pausedAt = now
    }

    public func resume(at now: Date = Date()) {
        guard let pausedAt else { return }
        pausedTotal += now.timeIntervalSince(pausedAt)
        lastSplitAt = lastSplitAt.addingTimeInterval(now.timeIntervalSince(pausedAt))
        self.pausedAt = nil
    }

    public var currentPrescription: Prescription? {
        plan.items.indices.contains(currentIndex) ? plan.items[currentIndex] : nil
    }

    public func setsDone(for exerciseID: String) -> Int {
        sets.filter { $0.exerciseID == exerciseID }.count
    }

    public func logSet(_ set: LoggedSet, now: Date = Date()) {
        sets.append(set)
        let rest = plan.items.first { $0.exerciseID == set.exerciseID }?.restSeconds ?? 0
        restEndsAt = rest > 0 ? now.addingTimeInterval(TimeInterval(rest)) : nil
        if let current = currentPrescription, current.exerciseID == set.exerciseID,
            setsDone(for: current.exerciseID) >= current.sets {
            advance()
        }
    }

    public func removeSet(id: UUID) {
        sets.removeAll { $0.id == id }
    }

    public func skipRest() { restEndsAt = nil }

    public func advance() {
        if currentIndex < plan.items.count - 1 { currentIndex += 1 }
    }

    /// Marks a lap, round, interval or pool length.
    public func markSplit(distanceMetres: Double? = nil, restSeconds: Double? = nil, at now: Date = Date()) {
        splits.append(
            Split(seconds: now.timeIntervalSince(lastSplitAt), distanceMetres: distanceMetres, restSeconds: restSeconds)
        )
        lastSplitAt = now
    }

    public func addAttempt(_ attempt: Attempt) { attempts.append(attempt) }

    public var comparison: [PlannedVersusDone] {
        plan.items.map {
            PlannedVersusDone(exerciseID: $0.exerciseID, plannedSets: $0.sets, doneSets: setsDone(for: $0.exerciseID))
        }
    }

    /// The last logged set of an exercise, for pre-filling (spec 8.3).
    public static func lastSet(of exerciseID: String, in history: [Workout]) -> LoggedSet? {
        for workout in history.sorted(by: { $0.start > $1.start }) {
            if let set = workout.sets.last(where: { $0.exerciseID == exerciseID }) { return set }
        }
        return nil
    }

    public func finish(rpe: Int?, note: String, at now: Date = Date()) -> Workout {
        if isPaused { resume(at: now) }
        let end = start.addingTimeInterval(elapsed(at: now))
        return Workout(
            id: id, title: plan.title, sportID: plan.sportID, trainingType: plan.trainingType, event: plan.event,
            sessionType: plan.sessionType, isPlanned: plan.isPlanned,
            mode: plan.mode, start: start, end: end, rpe: rpe, note: note, sets: sets, attempts: attempts,
            splits: splits,
            poolLengthMetres: plan.mode == .poolLaps ? poolLengthMetres : nil,
            stroke: plan.mode == .poolLaps ? stroke : nil,
            match: plan.mode == .match ? match : nil, distanceMetres: distanceMetres,
            equipmentIDs: Array(Set(plan.items.compactMap { $0.exercise?.equipmentIDs.first }).filter { $0 != "none" })
                .sorted())
    }
}
