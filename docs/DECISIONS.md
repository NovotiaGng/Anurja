# Anurja: Decisions

Each entry: the decision, then why.

## Phase 1

1. **Recovery point is the annotated tag `pre-anurja-rework` on `c6df5cf`; work happens on branch `anurja-rework`.** The brief asks for a tag before any change and a new branch. Uncommitted edits to `Anurja1/Shared/Localizable.xcstrings` and Xcode user-state files that were on disk at the start are not in the tag. They were left as they were, uncommitted.
2. **The spec was copied to `docs/ANURJA_SPEC.md`** from `~/Downloads/files/ANURJA_SPEC.md`. The brief names that path as the source of truth. The `.docx` product write-up was not used, because the brief names the Markdown spec as authoritative.
3. **The real project is `Anurja1/Anurja.xcodeproj`.** The root `Anurja1.xcodeproj` is the Xcode new-project template and builds only `Anurja1App.swift` and `ContentView.swift`. It is not backend, so it is not slated for deletion unless approved separately.
4. **On-device ML counts as backend when it is a service** (model loading, inference, training, personalisation), and its result types count as SHARED when views display them. Per the brief, BACKEND covers repositories and services, not just networking.

## Phase 3

5. **The project file was edited by hand, not regenerated.** XcodeGen is not installed on this Mac. `project.yml` needed no change because it globs the source folders. The new files reuse the project IDs of files they replace: `Shared/CompanionLink.swift` took `SharedStore.swift`'s entries (same four targets) and `Anurja/Boundaries.swift` took `Persistence.swift`'s (app target).
6. **Boundary protocols live in one file each, with stand-ins that return nothing.** `HealthDataProvider`, `LogRepository`, `NotificationScheduling` and `ExerciseDetectionService` are in `Anurja/Boundaries.swift`, and `CompanionLink` is in `Shared/CompanionLink.swift` because the watch target uses it too. The stand-ins report "no data" or "unavailable" and never invent values, so the rule against mock code in production paths holds. Phases 5 and 6 replace them.
7. **No simulated glucose.** `GlucoseMath.simulated` was deleted, so Home and Trends stay empty until a real source is connected. Peaks and the chart appear only with real data. The UI test now checks that Trends opens, not that peaks exist.
8. **A connect button only shows "connected" when access was granted.** With the stand-in provider, Connect watch and Connect CGM go back to idle. "Skip for now" moves on without marking anything connected. The button text dropped "use demo data", and its Hindi and Tamil text were kept by shortening the existing translations.
9. **Without camera detection, the coach falls back to manual rep entry.** The screen shows the exercise guide, says detection is not available yet, and takes reps from a stepper. Finish set saves the session as before. Once `ExerciseDetectionService` reports `.ready`, the live skeleton and the detected rep count take over.
10. **Meals no longer carry photos or predicted rises.** The camera option, food recognition, the "What to expect" card and the meal insight sheet went with their engines. The `photoFile` and `predictedRise` fields on `MealLog` stay as `nil` so data already saved still decodes.
11. **`NSMotionUsageDescription` was removed as well.** Core Motion was used only by `MotionService` in the deleted `Services.swift`, so the key was dead after deletion. The HealthKit and camera usage strings and the HealthKit entitlement stay, because Phases 5 and 6 use them.
12. **Stale string-catalog keys were removed by comparing against the compiler's extracted strings.** 226 keys are no longer referenced by any source file that still exists. Keys marked `manual` were kept because they are looked up by raw value at run time. The catalog was rewritten with Foundation's JSON writer, so key order can differ from Xcode's until Xcode next saves the file.
13. **`AppState` takes its services as optional arguments** and builds the defaults inside `init`, because default arguments run outside the main actor.
14. **The root starter project and `tools/make_catalog.py` were deleted (approved by the user).** `Anurja1.xcodeproj` at the repo root was the Xcode new-project template and built only `Anurja1App.swift` and `ContentView.swift`. `make_catalog.py` was the last non-Swift code in the repo. Nothing else referred to any of them, apart from one README line, which was removed too.
