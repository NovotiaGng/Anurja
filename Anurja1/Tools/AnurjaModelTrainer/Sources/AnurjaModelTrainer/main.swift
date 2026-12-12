import Foundation
import TrainerCore

// AnurjaModelTrainer: trains the exercise classifier from recordings
// exported by the app's data collection mode.
//
//   AnurjaModelTrainer train --data <folder> --output <folder> [--version 1.0] [--allow-synthetic]
//   AnurjaModelTrainer synthesize --output <folder> [--participants 4]   (pipeline tests only)

func value(_ flag: String, in arguments: [String]) -> String? {
    arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
}

let arguments = Array(CommandLine.arguments.dropFirst())
let usage = """
    Usage:
      AnurjaModelTrainer train --data <folder> --output <folder> [--version 1.0] [--allow-synthetic]
      AnurjaModelTrainer synthesize --output <folder> [--participants 4]
    """

do {
    switch arguments.first {
    case "train":
        guard let data = value("--data", in: arguments), let output = value("--output", in: arguments) else {
            print(usage)
            exit(64)
        }
        let recordings = try Dataset.load(from: URL(filePath: data))
        let evaluation = try Trainer.run(
            recordings: recordings, output: URL(filePath: output), version: value("--version", in: arguments) ?? "1.0",
            allowSynthetic: arguments.contains("--allow-synthetic"))
        print(
            String(
                format: "Leave-one-person-out accuracy: %.1f%% over %d participants.", evaluation.accuracy * 100,
                evaluation.folds.count))
        print("Wrote AnurjaExerciseClassifier.mlmodel and MODEL_CARD.md to \(output).")
    case "synthesize":
        guard let output = value("--output", in: arguments) else {
            print(usage)
            exit(64)
        }
        let folder = URL(filePath: output)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let recordings = SyntheticRecordings.make(participants: Int(value("--participants", in: arguments) ?? "") ?? 4)
        for recording in recordings {
            try JSONEncoder().encode(recording).write(
                to: folder.appending(path: "synthetic-\(recording.id.uuidString).json"))
        }
        print("Wrote \(recordings.count) SYNTHETIC recordings to \(output). Use them only to test the pipeline.")
    default:
        print(usage)
        exit(64)
    }
} catch {
    print("Error: \(error)")
    exit(1)
}
