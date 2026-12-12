import AnurjaKit
import CreateML
import Foundation
import TabularData

/// One feature window with its label and who performed it.
public struct TrainingRow: Sendable {
    public var participant: String
    public var exerciseID: String
    public var features: [Double]
}

public enum TrainerError: Error, CustomStringConvertible {
    case noRecordings(URL)
    case syntheticData([String])
    case tooFewParticipants(Int)
    case tooFewWindows

    public var description: String {
        switch self {
        case .noRecordings(let url): "No recordings (*.json) found in \(url.path)."
        case .syntheticData(let ids):
            """
            \(ids.count) recordings are synthetic. Synthetic data only tests the pipeline; pass --allow-synthetic \
            to run it, and the model will be marked not for release.
            """
        case .tooFewParticipants(let count):
            "Leave-one-person-out evaluation needs at least 2 participants; found \(count)."
        case .tooFewWindows: "The recordings give too few 3-second windows to train on."
        }
    }
}

public enum Dataset {
    public static func load(from folder: URL) throws -> [LabelledRecording] {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter {
            $0.pathExtension == "json"
        }
        let recordings = try files.map { try JSONDecoder().decode(LabelledRecording.self, from: Data(contentsOf: $0)) }
        guard !recordings.isEmpty else { throw TrainerError.noRecordings(folder) }
        return recordings
    }

    public static func rows(_ recordings: [LabelledRecording]) -> [TrainingRow] {
        recordings.flatMap { recording in
            recording.windows().map {
                TrainingRow(participant: recording.participantCode, exerciseID: recording.exerciseID, features: $0)
            }
        }
    }

    static let target = "exercise"

    static func frame(_ rows: [TrainingRow]) -> DataFrame {
        var frame = DataFrame()
        for (index, name) in FeatureExtractor.featureNames.enumerated() {
            frame.append(column: Column(name: name, contents: rows.map { $0.features[index] }))
        }
        frame.append(column: Column(name: target, contents: rows.map(\.exerciseID)))
        return frame
    }
}

/// Leave-one-person-out results: every participant's windows are scored by
/// a model that never saw that person.
public struct Evaluation: Sendable {
    public struct Fold: Sendable {
        public var participant: String
        public var windows: Int
        public var correct: Int
        public var accuracy: Double { windows == 0 ? 0 : Double(correct) / Double(windows) }
    }

    public var folds: [Fold]
    /// [true exercise: [predicted exercise: count]]
    public var confusion: [String: [String: Int]]

    public var accuracy: Double {
        let total = folds.map(\.windows).reduce(0, +)
        return total == 0 ? 0 : Double(folds.map(\.correct).reduce(0, +)) / Double(total)
    }

    public func recall(_ exerciseID: String) -> Double {
        let row = confusion[exerciseID] ?? [:]
        let total = row.values.reduce(0, +)
        return total == 0 ? 0 : Double(row[exerciseID] ?? 0) / Double(total)
    }
}

public enum Trainer {
    static func train(_ rows: [TrainingRow]) throws -> MLBoostedTreeClassifier {
        try MLBoostedTreeClassifier(
            trainingData: Dataset.frame(rows), targetColumn: Dataset.target,
            featureColumns: FeatureExtractor.featureNames)
    }

    public static func leavePersonOut(_ rows: [TrainingRow]) throws -> Evaluation {
        let participants = Array(Set(rows.map(\.participant))).sorted()
        guard participants.count >= 2 else { throw TrainerError.tooFewParticipants(participants.count) }
        var folds: [Evaluation.Fold] = []
        var confusion: [String: [String: Int]] = [:]
        for person in participants {
            let train = rows.filter { $0.participant != person }, test = rows.filter { $0.participant == person }
            guard Set(train.map(\.exerciseID)).count >= 2 else { continue }
            let model = try Self.train(train)
            let predicted = try model.predictions(from: Dataset.frame(test))
            var correct = 0
            for (row, guess) in zip(test, predicted) {
                let label = guess as? String ?? ""
                if label == row.exerciseID { correct += 1 }
                confusion[row.exerciseID, default: [:]][label, default: 0] += 1
            }
            folds.append(.init(participant: person, windows: test.count, correct: correct))
        }
        return Evaluation(folds: folds, confusion: confusion)
    }

    /// Trains on everything, evaluates leave-one-person-out, and writes the
    /// Core ML model and its model card to `output`.
    @discardableResult
    public static func run(
        recordings: [LabelledRecording], output: URL, version: String, allowSynthetic: Bool
    ) throws -> Evaluation {
        let synthetic = recordings.filter(\.isSynthetic)
        if !synthetic.isEmpty && !allowSynthetic { throw TrainerError.syntheticData(synthetic.map(\.id.uuidString)) }
        let rows = Dataset.rows(recordings)
        guard rows.count >= 10, Set(rows.map(\.exerciseID)).count >= 2 else { throw TrainerError.tooFewWindows }
        let evaluation = try leavePersonOut(rows)
        let model = try train(rows)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let notForRelease = !synthetic.isEmpty
        let metadata = MLModelMetadata(
            author: "Anurja",
            shortDescription: "Names the exercise from 3 seconds of body-landmark and watch-motion features."
                + (notForRelease ? " SYNTHETIC DATA: NOT FOR RELEASE." : ""),
            license: "Proprietary. Trained on consented recordings.", version: version,
            additional: [
                "featureCount": "\(FeatureExtractor.featureNames.count)", "libraryVersion": LibraryVersion.current,
                "syntheticData": notForRelease ? "yes" : "no"
            ])
        try model.write(to: output.appending(path: "AnurjaExerciseClassifier.mlmodel"), metadata: metadata)
        let card = ModelCard.markdown(recordings: recordings, rows: rows, evaluation: evaluation, version: version)
        try card.write(to: output.appending(path: "MODEL_CARD.md"), atomically: true, encoding: .utf8)
        return evaluation
    }
}

public enum ModelCard {
    public static func markdown(
        recordings: [LabelledRecording], rows: [TrainingRow], evaluation: Evaluation, version: String,
        date: Date = Date()
    ) -> String {
        let synthetic = recordings.contains(where: \.isSynthetic)
        let exercises = Set(rows.map(\.exerciseID)).sorted()
        let participants = Set(recordings.map(\.participantCode)).count
        func percent(_ fraction: Double) -> String { String(format: "%.1f%%", fraction * 100) }
        var lines: [String] = []
        lines.append("# Model card: AnurjaExerciseClassifier \(version)")
        if synthetic {
            lines.append("")
            lines.append(
                """
                > **SYNTHETIC DATA. NOT FOR RELEASE.** This model was trained on generated poses to test the \
                pipeline. Its numbers say nothing about real people.
                """
            )
        }
        lines += [
            "",
            """
            Trained \(date.formatted(.iso8601.year().month().day())) with Create ML (boosted trees). Library \
            version \(LibraryVersion.current).
            """,
            "",
            "## Intended use",
            intendedUse,
            "",
            "## Data",
            synthetic
                ? """
                - Recordings: \(recordings.count) generated, synthetic recordings for \(participants) made-up \
                participants. No real person.
                """
                : """
                - Recordings: \(recordings.count), from \(participants) participants, all adults who gave consent \
                in the app. Landmarks and motion only; no video.
                """,
            "- Windows: \(rows.count) (3 s long, every 1.5 s, full body in view).", "",
            "| Exercise | Windows | Leave-one-person-out recall |", "|---|---|---|"
        ]
        for exercise in exercises {
            lines.append(
                """
                | \(exercise) | \(rows.filter { $0.exerciseID == exercise }.count) | \
                \(percent(evaluation.recall(exercise))) |
                """
            )
        }
        lines += evaluationSection(evaluation, percent: percent)
        lines += limitsSection
        return lines.joined(separator: "\n")
    }

    static func evaluationSection(_ evaluation: Evaluation, percent: (Double) -> String) -> [String] {
        var lines = [
            "", "## Evaluation",
            """
            Leave one person out: each participant is scored by a model trained without them, so the result \
            reflects people the model has never seen.
            """,
            "",
            """
            - Overall accuracy: \(percent(evaluation.accuracy)) over \
            \(evaluation.folds.map(\.windows).reduce(0, +)) windows.
            """,
            "",
            "| Participant | Windows | Accuracy |", "|---|---|---|"
        ]
        for fold in evaluation.folds {
            lines.append("| \(fold.participant) | \(fold.windows) | \(percent(fold.accuracy)) |")
        }
        return lines
    }

    static let intendedUse = """
        Names the exercise in Anurja's camera auto mode from 3-second windows of body-landmark and watch-motion \
        features. The athlete confirms or corrects every result. It is not a medical device and makes no \
        judgement about health or injury.
        """

    static let limitsSection: [String] = [
        "", "## Features", FeatureExtractor.featureNames.joined(separator: ", "), "",
        "## Limits",
        """
        - Only the exercises listed above. Anything else will be named as the closest of them, so the app asks \
        the athlete to confirm.
        """,
        """
        - Accuracy drops with poor light, loose clothing, equipment hiding the body, other people in view, or \
        camera angles unlike the recordings.
        """,
        """
        - The participants may not represent every body type, age or level of experience. Check the participant \
        count before trusting the numbers.
        """,
        ""
    ]
}
