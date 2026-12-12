# Anurja

Anurja is a native SwiftUI training and health monitoring app for athletes, coaches, trainers and everyday fitness users. The product spec is [`docs/ANURJA_SPEC.md`](docs/ANURJA_SPEC.md); decisions are in [`docs/DECISIONS.md`](docs/DECISIONS.md).

Run `pod install` in this folder once (it fetches MediaPipe, the only CocoaPods dependency), then open `Anurja.xcworkspace` in Xcode 26 or later. The app targets iOS 17 on iPhone and iPad, in light and dark mode. The paired watch app targets watchOS 10. All code is Swift.

Everything for the project lives in this folder. SwiftLint 0.65.1 comes from Swift Package Manager ([SwiftLintPlugins](https://github.com/SimplyDanny/SwiftLintPlugins)) and runs as a build plugin on every target and package; its rules are in `.swiftlint.yml`, and the two packages point to it from their own `.swiftlint.yml`. The first time you build, Xcode asks you to trust the plugin.

## Layout

| Path | What it holds |
|---|---|
| `AnurjaKit/` | Swift package shared by every target: models, the sport, training, program, exercise, equipment and food libraries, the workout recorder, and the service protocols with their stand-ins. Unit tests in `AnurjaKit/Tests`. |
| `Anurja/` | iPhone and iPad app. `AnurjaApp`, `RootView` and `AppModel` at the top; `Extensions/` (labels, `AppModel` queries), `Features/` (one folder per screen area: Today, Train, Workout, Detection, Nutrition, Trends, Profile, Coach, Onboarding), `Services/` (iCloud, Home, NFC, Bluetooth, camera, notifications, App Intents, Live Activity), `Utils/` (theme, shared components, preview samples), `Resources/`. |
| `docs/` | Spec, decisions, audit and App Store readiness notes. |
| `Tools/AnurjaModelTrainer/` | macOS package that trains the exercise classifier. |
| `AnurjaWidget/` | Home Screen and Lock Screen widgets, and the workout Live Activity. |
| `AnurjaWatch/`, `AnurjaWatchWidget/` | Watch app (set logging with the Digital Crown, rest timer with haptics, readiness glance) and complications. |
| `Shared/` | Colours, the string catalog and the Live Activity attributes, compiled into every target. |

## App flow

```
Welcome → Everyday Fitness or Athlete → goal or sport → about you → experience and schedule
→ health check (doctor advice on any yes) → parental consent if under 18 → privacy (Continue with Apple or Skip for now)
→ your plan is ready
iPhone tabs: Today · Train · Nutrition · Trends; Profile opens from the avatar on Today
iPad: a sidebar with the same sections plus Profile and the coach dashboard (Squad, Compare, Plan builder, Gym control)
```

- **Today**: up next, readiness with what drove it (or a Connect Health button), weekly goals, quick logging of water, meals and weight, room conditions.
- **Train**: start or repeat a workout; libraries for sports, training types, programs, exercises (with substitutions) and equipment; QR and NFC equipment lookup; camera rep counting; history and personal bests.
- **Workout**: records in all seven logging modes (sets/reps/load, distance and pace, intervals, pool laps, attempts, match, timed), then effort (RPE 1 to 10), notes and a summary with new bests and planned against done.
- **Nutrition**: energy and protein ranges as general guidance, meals by slot, food search, favourites, water.
- **Trends**: weekly training load and vitals against the person's own baseline.
- **Profile**: your details and mode switch, connected devices, sharing, privacy (consents, CSV export, delete all data), Home view scenes, notifications with quiet hours.

## Targets

| Scheme | Product | Bundle id |
|---|---|---|
| Anurja | iPhone and iPad app | `com.novotia.anurja` |
| AnurjaWatch | watchOS app, embedded in the iPhone app | `com.novotia.anurja.watchkitapp` |
| AnurjaWidget | Widgets and Live Activity | `com.novotia.anurja.widget` |
| AnurjaWatchWidget | Watch complications | `com.novotia.anurja.watchkitapp.widget` |

Run the package tests with `swift test` in `AnurjaKit/`.

## Services (Phase 5)

| Service | Implementation | Where |
|---|---|---|
| Storage | SwiftData, versioned schema (`AnurjaSchemaV1`), file protected until first unlock | `AnurjaKit/Store.swift` |
| Readiness and load | Pure Swift engine: sleep, HRV and resting HR against a 28-day per-device baseline, session load (minutes × RPE), acute 7-day against chronic 28-day load, data-quality flags | `AnurjaKit/Readiness.swift` |
| Wearable data | One normalised model, source priority and de-duplication | `AnurjaKit/Normalization.swift` |
| Apple Health | Read and write, background delivery | `Shared/HealthKitProvider.swift`, `Shared/HealthKitProvider+Queries.swift` |
| Watch | Live HKWorkoutSession on the watch; vitals sent to the phone, which is the only writer to Health | `AnurjaWatch/LiveWorkout.swift`, `Shared/WatchLink.swift` |
| iCloud and coach sharing | CKSyncEngine on the private database; one CKShare zone per coach with a filtered summary; Sign in with Apple | `Anurja/Services/CloudSync.swift` |
| Home, NFC, QR, Bluetooth | HomeKit rooms, sensors and scenes; NDEF tags; VisionKit QR; Bluetooth heart rate | `Anurja/Services/HomeKitEnvironment.swift`, `Anurja/Services/DeviceConnections.swift`, `Anurja/Services/EquipmentTags.swift` |
| Notifications | Local, with quiet hours | `Anurja/Services/LocalNotifications.swift` |
| Exercise detection | Joint angles, rep counting, form cues and clock alignment in pure Swift; camera capture; MediaPipe Pose Landmarker (lite); watch motion streaming; data collection mode | `AnurjaKit/Detection.swift` (and `PoseFeatures`, `RepCounting`, `DetectionSession`), `Anurja/Services/CameraDetection.swift`, `Anurja/Services/MediaPipePose.swift`, `AnurjaWatch/MotionStreamer.swift`, `Anurja/Features/Detection/DataCollection.swift` |

## Model training

`Tools/AnurjaModelTrainer` is a macOS command-line tool that trains the exercise classifier from recordings exported by the app's data collection mode:

```
cd Tools/AnurjaModelTrainer
swift run AnurjaModelTrainer train --data <recordings folder> --output <folder> --version 1.0
```

It writes `AnurjaExerciseClassifier.mlmodel` and `MODEL_CARD.md` with the leave-one-person-out results. Add the model to the Anurja target to turn on auto mode. `swift run AnurjaModelTrainer synthesize --output <folder>` makes synthetic recordings for testing the pipeline; a model trained on them is marked not for release. Run its tests with `swift test` in that folder.

Debug builds accept `-AnurjaInMemoryStore` to start from an empty store without iCloud (the UI tests use it).

## Testing

- `swift test` in `AnurjaKit/`: readiness, load, normalisation, storage, sync naming, detection (with recorded-pose fixtures in `Tests/AnurjaKitTests/Fixtures/`) and performance budgets.
- `swift test` in `Tools/AnurjaModelTrainer/`: the trainer and its leave-one-person-out evaluation.
- The Anurja scheme's UI tests, on iPhone and iPad simulators: onboarding, workout logging, nutrition, deleting data, camera setup, coach sharing up to Sign in with Apple, and Hindi and Tamil launch.
- On a device, debug builds show the camera's frame rate, thermal state and battery use while counting.

Before release, see `docs/APP_STORE_READINESS.md`.

## Signing

Set a Development Team on all four targets before running on a device. Enable these capabilities:

- App Group `group.com.novotia.anurja` on the iPhone app, the widget, the watch app and the watch widget.
- HealthKit (with background delivery) on the iPhone app, and HealthKit on the watch app.
- iCloud with CloudKit, container `iCloud.com.novotia.anurja`, Push Notifications and Sign in with Apple on the iPhone app.
- HomeKit, and NFC Tag Reading, on the iPhone app.

## Info.plist

- `NSCameraUsageDescription`: rep counting and equipment QR codes, processed on device.
- `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription`: workouts, meals, water and the vitals the person allows.
- `NSHomeKitUsageDescription`, `NFCReaderUsageDescription`, `NSBluetoothAlwaysUsageDescription`: room conditions and scenes, equipment tags, heart rate sensors.
- `UIBackgroundModes` `remote-notification` (iCloud changes) and `CKSharingSupported` (coach invitations).
- `NSSupportsLiveActivities`: the workout in progress.
- iPhone portrait; iPad all orientations. Localisations `en`, `hi`, `ta`.

## Limitations

- Camera counting runs MediaPipe on the device's camera; the simulator has no camera, so it shows as not available there. Auto mode needs a model trained on real recordings.
- Watch brand accounts, aggregators and file import (FIT, GPX, TCX) are not available. Bluetooth fitness machines (FTMS) and power meters have tested decoders but are not connected yet.
- Workouts start on the iPhone; the watch joins them.
- Most strings are in English only; Hindi and Tamil fall back to English until translated in `Shared/Localizable.xcstrings`. The welcome screen, the Continue button and the tab names are translated.
- Library content (sport, exercise and food names, cues) is English data.
