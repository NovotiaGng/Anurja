import Foundation
import Testing
@testable import AnurjaKit

@Suite("Sync record names")
struct SyncNamingTests {
    @Test func namesRoundTrip() throws {
        let keys = [UUID().uuidString, "me", "Dal makhani|1.5", "दाल चावल|2", "a/b+c=d"]
        for key in keys {
            let name = try #require(SyncRecordName.name(kind: .favourite, key: key))
            #expect(name.allSatisfy { $0.isLetter || $0.isNumber || "._-".contains($0) })
            let parsed = try #require(SyncRecordName.parse(name))
            #expect(parsed.kind == .favourite && parsed.key == key)
        }
    }

    @Test func rejectsUnknownAndOverlongNames() {
        #expect(SyncRecordName.parse("recipe.bWU") == nil)
        #expect(SyncRecordName.parse("nodot") == nil)
        #expect(SyncRecordName.name(kind: .meal, key: String(repeating: "x", count: 300)) == nil)
    }
}

@Suite("Detection fixtures")
struct FixtureTests {
    static var fixtures: [URL] {
        let folder = Bundle.module.url(forResource: "Fixtures", withExtension: nil)
        return
            ((try? FileManager.default.contentsOfDirectory(
                at: folder ?? URL(filePath: "/"), includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    @Test func fixturesArePresent() {
        #expect(!Self.fixtures.isEmpty)
    }

    @Test(arguments: fixtures)
    func countsTheLabelledReps(_ url: URL) throws {
        let recording = try JSONDecoder().decode(LabelledRecording.self, from: Data(contentsOf: url))
        // Synthetic fixtures must say so in their name, so they are never mistaken for people.
        #expect(recording.isSynthetic == url.lastPathComponent.hasPrefix("synthetic-"))
        var session = DetectionSession(mode: .assisted, exerciseID: recording.exerciseID, classifier: nil)
        recording.frames.forEach { session.add($0) }
        session.add(recording.motion)
        let result = session.finish()
        let set = try #require(result)
        #expect(
            abs(set.reps - recording.reps) <= 1,
            "\(url.lastPathComponent): counted \(set.reps), labelled \(recording.reps)")
    }
}

@Suite("Performance")
struct PerformanceTests {
    private func elapsed(_ work: () throws -> Void) rethrows -> Double {
        let clock = ContinuousClock()
        let duration = try clock.measure(work)
        return Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }

    /// Five years of daily training.
    private var history: [Workout] {
        let now = Date()
        return (0..<1825).map { day in
            let start = now.addingTimeInterval(-Double(day) * 86_400)
            return Workout(
                title: "Session", sessionType: .strength, isPlanned: false, mode: .setsRepsLoad, start: start,
                end: start.addingTimeInterval(3600), rpe: 6)
        }
    }

    @Test func loadAndReadinessOverFiveYears() {
        let workouts = history
        let now = Date()
        let samples = (0..<1825 * 4).map { index in
            VitalSample(
                kind: .heartRateVariability, value: 60 + Double(index % 7),
                date: now.addingTimeInterval(-Double(index) * 21_600), sourceID: "watch")
        }
        let seconds = elapsed {
            for _ in 0..<10 {
                _ = TrainingLoad(workouts: workouts, on: now)
                _ = TrainingLoad.weeklyTotals(workouts, weeks: 52, endingOn: now)
                _ = ReadinessEngine.score(
                    ReadinessInputs(
                        sleep: SleepSummary(asleepHours: 7), hrvSamples: samples,
                        restingHeartRateSamples: samples.map {
                            VitalSample(kind: .restingHeartRate, value: $0.value - 10, date: $0.date, sourceID: "watch")
                        }, workouts: workouts), on: now)
            }
        }
        // Ten refreshes of a five-year history, well under the time of a screen change.
        print("Performance: 10 readiness refreshes over 5 years took \(seconds) s")
        #expect(seconds < 2, "took \(seconds) s")
    }

    @Test @MainActor func storeWithThousandsOfWorkouts() throws {
        let store = try SwiftDataStore(inMemory: true)
        let workouts = Array(history.prefix(3000))
        let save = elapsed { workouts.forEach(store.save) }
        var loaded: [Workout] = []
        let load = elapsed { loaded = store.workouts() }
        print("Performance: saving 3000 workouts took \(save) s, loading them \(load) s")
        #expect(loaded.count == workouts.count)
        #expect(save < 10, "saving took \(save) s")
        #expect(load < 1, "loading took \(load) s")
    }

    /// The pipeline must keep up with the camera with plenty to spare: one
    /// minute of 30 fps frames in well under a second.
    @Test func detectionKeepsUpWithTheCamera() throws {
        let url = try #require(FixtureTests.fixtures.first)
        let recording = try JSONDecoder().decode(LabelledRecording.self, from: Data(contentsOf: url))
        var frames: [PoseFrame] = []
        while frames.count < 1800 {
            let offset = (frames.last?.time ?? 0) + 1.0 / 30
            let base = recording.frames.first?.time ?? 0
            frames += recording.frames.map {
                var shifted = $0; shifted.time = $0.time - base + offset; return shifted
            }
        }
        frames = Array(frames.prefix(1800))
        var session = DetectionSession(mode: .assisted, exerciseID: recording.exerciseID, classifier: nil)
        let seconds = elapsed {
            frames.forEach { session.add($0) }
            _ = session.finish()
        }
        let framesPerSecond = Double(frames.count) / seconds
        print("Performance: detection ran at \(Int(framesPerSecond)) frames a second")
        #expect(framesPerSecond > 300, "\(Int(framesPerSecond)) frames a second")
    }
}

@Suite("Camera frame rate")
struct FrameRateTests {
    @Test func slowsForHeatAndLongSessions() {
        #expect(CameraFrameRate.target(thermal: .nominal, runningFor: 60) == 30)
        #expect(CameraFrameRate.target(thermal: .fair, runningFor: 11 * 60) == 20)
        #expect(CameraFrameRate.target(thermal: .serious, runningFor: 60) == 15)
        #expect(CameraFrameRate.target(thermal: .critical, runningFor: 0) == 10)
    }
}
