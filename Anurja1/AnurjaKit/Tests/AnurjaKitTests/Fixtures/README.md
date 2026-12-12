# Detection fixtures

Every `*.json` file here is a `LabelledRecording`, and `QualityTests` runs
each one through `DetectionSession` and checks the counted reps against the
labelled count.

- `synthetic-*.json` files are generated poses (made with
  `AnurjaModelTrainer synthesize`), marked `isSynthetic: true`. They keep the
  harness running; they are not recordings of people.
- Recordings of real people, exported from the app's data collection mode
  with consent, can be added here to test the counter against real
  movement. Name them `recorded-<exercise>-<n>.json`. Check that the
  participant agreed to their landmarks being used for testing.
