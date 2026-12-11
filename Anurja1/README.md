# Anurja

Anurja is a native SwiftUI app for people recently diagnosed with diabetes. It explains meal and activity patterns in a calm voice, suggests what to do when glucose leaves the target range, and never gives medication or insulin dosing advice.

Open `Anurja.xcodeproj` in Xcode 26 or later. The app targets iOS 17, portrait, iPhone only. The paired watch app targets watchOS 10. There are no third-party packages.

## App flow

```
Landing → Let's learn your pattern (Watch + CGM) → Tell us about you (name, age, height, weight → BMI)
→ Any allergies? → Do you take insulin? → Your prescribed medicine → You're all set → Dashboard (Home)
Tabs: Home · Trends · Meals · Habits · Me
  Meals  → Add meal → Food library → Review meal → Log insulin pop-up
  Habits → Your next step (Next Goal, Remind me)
  Me     → Profile page
```

- **Home**: current glucose in mg/dL, Time in Target range, chart with an am/pm axis and a 12 hr / 24 hr / 1 week zoom, Est. GMI with a month-on-month comparison, Steps and Calories.
- **Trends**: opens instantly from the tab bar; glucose trend in mg/dL with the same zoom, Time in Target range, average, Est. GMI, Highest peak and Lowest peak (value, time, ↑/↓ change in mg/dL, and the meal before a peak).
- **Meals**: Add meal (food library with a search box and category drop-down), a Log insulin pop-up right below it (time, units, and whether it was before a meal, after a meal or around activity, matched automatically), Carbs today vs target, and How your meals landed (↑ mg/dL rise).
- **Habits**: Your change right now, Your next step, Walk after lunch (pre-filled from step counting), Was it difficult?, fortnightly review, and 8 coached exercises.
- **Me**: profile, medical info, targets (fasting 70–130 mg/dL, after meals < 180 mg/dL, carbs per day), devices.

## Motion detection

- **Exercise coach**: a guide figure and cues per exercise, with manual rep entry. Camera rep detection is not built yet (it goes behind `ExerciseDetectionService` in `Anurja/Boundaries.swift`). Exercises: bodyweight squat, chair sit-to-stand, split squat, knee-raise march, wall push-up, arm curl, overhead press, side arm raise.
- **Walk after a meal**: steps, distance, energy and heart rate during the walk are read through `HealthDataProvider` (`Anurja/Boundaries.swift`).

## Targets

| Scheme | Product | Bundle id |
|---|---|---|
| Anurja | iPhone app | `com.novotia.anurja` |
| AnurjaWatch | watchOS app, embedded in the iPhone app | `com.novotia.anurja.watchkitapp` |
| AnurjaWidget | Home and Lock Screen widget | `com.novotia.anurja.widget` |
| AnurjaWatchWidget | Watch complications | `com.novotia.anurja.watchkitapp.widget` |

Regenerate the project with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`xcodegen generate`); `project.yml` is its source. The checked-in `Anurja.xcodeproj` already includes the new source files.

## Signing

Set a Development Team on Anurja, AnurjaWatch, AnurjaWidget, and AnurjaWatchWidget before running on a device. The App Group `group.com.novotia.anurja` must be enabled for the iPhone app, the widget, the watch app, and the watch widget. HealthKit must be enabled on the iPhone app.

## Info.plist

- `NSCameraUsageDescription`: exercise form, processed on device.
- `NSHealthShareUsageDescription`: glucose, steps, active calories and sleep.
- Portrait only, light appearance, localizations `en`, `hi`, and `ta`.

## Decisions

- The gamified dashboard and the "What brings you here" choice were removed; everyone lands on Home after onboarding.
- Est. GMI (Glucose Management Indicator, 3.31 + 0.02392 × mean mg/dL) replaces HbA1c and is stored once a month for the comparison.
- BMI labels use the WHO Asian cut-offs (23 and 25).
- `Anurja1App.swift` and `ContentView.swift` are the old template and are not part of any target.

## Limitations

- Anurja never suggests a dose.
- New strings are in English; Hindi and Tamil fall back to English until translated in `Localizable.xcstrings`.
- Health data, the phone–watch link and saved logs sit behind temporary stand-ins in `Anurja/Boundaries.swift` and `Shared/CompanionLink.swift` until the new backend lands: nothing is read from Health, nothing reaches the watch, and logs do not survive a relaunch.
