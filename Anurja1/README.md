# Anurja

Anurja is a native SwiftUI training and health monitoring app for athletes, coaches, trainers and everyday fitness users. The product spec is [`docs/ANURJA_SPEC.md`](../docs/ANURJA_SPEC.md); decisions are in [`docs/DECISIONS.md`](../docs/DECISIONS.md).

Open `Anurja.xcodeproj` in Xcode 26 or later. The app targets iOS 17 on iPhone and iPad, in light and dark mode. The paired watch app targets watchOS 10. All code is Swift.

## Layout

| Path | What it holds |
|---|---|
| `AnurjaKit/` | Swift package shared by every target: models, the sport, training, program, exercise, equipment and food libraries, the workout recorder, and the service protocols with their stand-ins. Unit tests in `AnurjaKit/Tests`. |
| `Anurja/` | iPhone and iPad app: screens, `AppModel`, App Intents, the ActivityKit controller. |
| `AnurjaWidget/` | Home Screen and Lock Screen widgets, and the workout Live Activity. |
| `AnurjaWatch/`, `AnurjaWatchWidget/` | Watch app (set logging with the Digital Crown, rest timer with haptics, readiness glance) and complications. |
| `Shared/` | Colours, the string catalog and the Live Activity attributes, compiled into every target. |

## App flow

```
Welcome → Everyday Fitness or Athlete → goal or sport → about you → experience and schedule
→ health check (doctor advice on any yes) → parental consent if under 18 → privacy consent → starter plan
iPhone tabs: Today · Train · Nutrition · Trends · More
iPad: a sidebar with the same sections plus the coach dashboard (Squad, Compare, Plan builder, Gym control)
```

- **Today**: readiness with what drove it (or an empty state), today's session, weekly goals, water, room conditions.
- **Train**: start or repeat a workout; libraries for sports, training types, programs, exercises (with substitutions) and equipment; QR and NFC equipment lookup; camera rep counting; history and personal bests.
- **Workout**: records in all seven logging modes (sets/reps/load, distance and pace, intervals, pool laps, attempts, match, timed), then effort (RPE 1 to 10), notes and a summary with new bests and planned against done.
- **Nutrition**: energy and protein ranges as general guidance, meals by slot, food search, favourites, water.
- **Trends**: weekly training load and vitals against the person's own baseline.
- **More**: profile and mode switch, connected devices, sharing, privacy (consents, CSV export, delete all data), Home view scenes, notifications with quiet hours.

## Targets

| Scheme | Product | Bundle id |
|---|---|---|
| Anurja | iPhone and iPad app | `com.novotia.anurja` |
| AnurjaWatch | watchOS app, embedded in the iPhone app | `com.novotia.anurja.watchkitapp` |
| AnurjaWidget | Widgets and Live Activity | `com.novotia.anurja.widget` |
| AnurjaWatchWidget | Watch complications | `com.novotia.anurja.watchkitapp.widget` |

Run the package tests with `swift test` in `AnurjaKit/`. `project.yml` describes the project for [XcodeGen](https://github.com/yonaskolb/XcodeGen); the checked-in `Anurja.xcodeproj` is kept in step with it by hand.

## Signing

Set a Development Team on all four targets before running on a device. The App Group `group.com.novotia.anurja` must be enabled for the iPhone app, the widget, the watch app and the watch widget. HealthKit must be enabled on the iPhone app.

## Info.plist

- `NSCameraUsageDescription`: rep counting and equipment QR codes, processed on device.
- `NSHealthShareUsageDescription`: workouts and the vitals the person allows.
- `NSSupportsLiveActivities`: the workout in progress.
- iPhone portrait; iPad all orientations. Localisations `en`, `hi`, `ta`.

## Limitations (until Phases 5 and 6)

- Every service is a stand-in: data lives in memory and is gone after a relaunch; Apple Health, iCloud sharing, Home, NFC, QR scanning, Bluetooth and camera detection report "not available".
- Strings added in Phase 4 are in English; Hindi and Tamil fall back to English until translated in `Shared/Localizable.xcstrings`.
- Library content (sport, exercise and food names, cues) is English data.
