import AnurjaKit
import Foundation
import Testing
@testable import TrainerCore

// SYNTHETIC DATA: these tests run the pipeline on generated poses. They show
// that it works end to end, not how well a model does on people.

@Suite("Trainer pipeline")
struct TrainerTests {
    @Test func refusesSyntheticDataUnlessAllowed() {
        let recordings = SyntheticRecordings.make(participants: 2, reps: 3)
        let output = URL.temporaryDirectory.appending(path: "trainer-\(UUID().uuidString)")
        #expect(throws: TrainerError.self) {
            try Trainer.run(recordings: recordings, output: output, version: "test", allowSynthetic: false)
        }
    }

    @Test func needsTwoParticipants() {
        let rows = Dataset.rows(SyntheticRecordings.make(participants: 1, reps: 3))
        #expect(throws: TrainerError.self) { try Trainer.leavePersonOut(rows) }
    }

    @Test func trainsEvaluatesAndWritesTheCard() throws {
        let recordings = SyntheticRecordings.make(participants: 3, reps: 4)
        let output = URL.temporaryDirectory.appending(path: "trainer-\(UUID().uuidString)")
        let evaluation = try Trainer.run(recordings: recordings, output: output, version: "test", allowSynthetic: true)
        #expect(evaluation.folds.count == 3)
        // Distinct synthetic movements should separate almost perfectly.
        #expect(evaluation.accuracy > 0.9)
        #expect(FileManager.default.fileExists(atPath: output.appending(path: "AnurjaExerciseClassifier.mlmodel").path))
        let card = try String(contentsOf: output.appending(path: "MODEL_CARD.md"), encoding: .utf8)
        #expect(card.contains("NOT FOR RELEASE"))
        #expect(card.contains("Leave one person out"))
    }
}
