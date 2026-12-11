# Anurja: Phase 2 Deletion Manifest

**Status: awaiting your approval. Nothing below has been deleted.**

This lists everything Phase 3 will remove, with the reason, and every SHARED file with exactly what is cut out of it. Paths are relative to the repository root. Line numbers refer to tag `pre-anurja-rework` and are given so you can check each split. Background is in `docs/AUDIT.md`.

Rule applied: backend goes, presentation stays. Where a view block shows **only** the output of a deleted engine (a glucose-rise prediction, an activity recommendation, a forecast), the block goes with the engine, because it has no data left to show. Every such block is listed by name in section 3.

---

## 1. Whole files and folders to delete

### 1.1 Server and Python tooling (tracked)

| Path | Why |
|:-----|:----|
| `backend/` (entire folder: `anurja_api/`, `ml/`, `models/*.joblib`, `models/report.json`, `data/foods.json`, `tests/`, `requirements.txt`, `.gitignore`) | FastAPI server, SQLite db layer, sklearn training. Python. |
| `Anurja1/tools/foodvision/` tracked files: `commons.py`, `openimages.py`, `prepare.py`, `train.py`, `ExtractFeatures.swift`, `report.json`, `openimages_credits.csv`, `.gitignore`, `__pycache__/prepare.cpython-314.pyc` | Food-photo model training pipeline |
| `Anurja1/tools/formcoach/` (`TrainFormModel.swift`, `FormNetwork.swift`, `CoreMLExport.swift`, `report.json`, `.gitignore`) | Form-model trainer; replaced by the Create ML trainer in Phase 6 |
| `Anurja1/tools/build_preview.py`, `Anurja1/tools/preview_template.html` | Bakes backend model weights into HTML |
| `Anurja1/Anurja - app preview.html`, `Anurja1/Anurja – iPhone preview.html` | Generated output of the above; contain the model weights |

### 1.2 Untracked local data (not in git, cannot be restored from the tag)

| Path | Size | Proposed action |
|:-----|:-----|:----------------|
| `Anurja1/tools/foodvision/data/` | ~10 GB downloaded photos | **Move** to `/Users/user12/Novotia_Products/Anurja-archive/foodvision-data/` (outside the repo), **not delete**. Tell me if you want it deleted instead. |
| `backend/.pytest_cache/` | small | Delete (cache) |

### 1.3 iPhone app sources

| Path | Why |
|:-----|:----|
| `Anurja1/Anurja/APIClient.swift` | HTTP client, DTOs, server URL setting |
| `Anurja1/Anurja/LocalDatabase.swift` | SQLite store; SwiftData replaces it in Phase 5 |
| `Anurja1/Anurja/Persistence.swift` | JSON state snapshot |
| `Anurja1/Anurja/Services.swift` | `NotificationService`, `MotionService` |
| `Anurja1/Anurja/HealthKitService.swift` | Rebuilt behind `HealthDataProvider` in Phase 5 |
| `Anurja1/Anurja/WatchConnectivityManager.swift` | Phone side of WCSession |
| `Anurja1/Anurja/GeneratedModel.swift` | Python-exported weights (synthetic training data) |
| `Anurja1/Anurja/FormFeatures.swift` | Feature vector for the old form models |
| `Anurja1/Anurja/InsightEngine.swift` | Diabetes meal-rise rules plus their display types; the only consumer (`MealInsightSheet`) is removed too (section 3) |
| `Anurja1/Anurja/Forecast.swift` | Glucose next-hour forecast and its tone; consumers removed (section 3) |
| `Anurja1/Anurja/FoodModels/FoodClassifier.mlmodel` | Food-photo classifier |
| `Anurja1/Anurja/FormModels/FormSquat.mlmodel`, `FormChairStand.mlmodel`, `FormLunge.mlmodel`, `FormMarch.mlmodel`, `FormLateralRaise.mlmodel` | Old form models; Phase 6 ships rule-based `FormAnalyzer` plus a Create ML recogniser |

### 1.4 Shared module, watch

| Path | Why |
|:-----|:----|
| `Anurja1/Shared/SharedStore.swift` | App Group snapshot persistence |
| `Anurja1/Shared/CompanionMessage.swift` | WatchConnectivity wire format |
| `Anurja1/AnurjaWatch/WatchConnectivityManager.swift` | Watch side of WCSession |

### 1.5 Packages

None. The app has no Swift packages or pods. Python packages go with `backend/` (`requirements.txt`).

---

## 2. Configuration changes

### 2.1 `Anurja1/Anurja/Info.plist`

| Key | Action | Why |
|:----|:-------|:----|
| `NSAppTransportSecurity` (dict with `NSAllowsLocalNetworking`) | Remove | Only for the local server |
| `NSLocalNetworkUsageDescription` | Remove | Only for the local server |
| `NSPhotoLibraryUsageDescription` | Remove | Only for picking a meal photo to recognise; that path is removed (3.6). Re-added in Phase 4 only if progress photos need it. |
| `NSCameraUsageDescription`, `NSHealthShareUsageDescription`, `NSMotionUsageDescription` | Keep unchanged in Phase 3 | Still used; reworded in Phase 4/5 |

### 2.2 Entitlements

**No removals.** HealthKit and the App Group `group.com.novotia.anurja` are both needed by the spec (Health data; widgets, Live Activities and the watch). The App Group loses its only user (`SharedStore`) in Phase 3 and gets new ones in Phase 4. Removing and re-adding it would churn provisioning profiles for nothing.

### 2.3 `Anurja1/Anurja/PrivacyInfo.xcprivacy`

No change in Phase 3. The UserDefaults declaration (CA92.1) is still needed because `@AppStorage` remains in `MainTabView.swift` (lines 177, 178, 461). It is rewritten in Phase 5.

### 2.4 Project files

- `Anurja1/Anurja.xcodeproj/project.pbxproj`: remove the file references, build files and group entries for every file in 1.3 and 1.4, including the six `.mlmodel` build files (lines 32–37, 563–568).
- `Anurja1/project.yml`: no file list to edit (it globs `Anurja/` and `Shared/`), so deleted files drop out automatically. The project will be regenerated or hand-edited so both stay identical. The choice will be recorded in DECISIONS.md.
- `Anurja1/Shared/Localizable.xcstrings`: remove keys that become stale after the cuts, so the build stays at zero warnings.
- `Anurja1/README.md`: remove the sections "Machine learning", "Database and backend", "Real HealthKit", the `NSLocalNetwork…` bullets and the server rows. The full rewrite happens in Phase 4.

---

## 3. SHARED files: exactly what is split out

"Remove" = deleted in Phase 3. "Keep" = stays as is. "Replace" = call goes through a new boundary protocol (section 4).

### 3.1 `Anurja1/Anurja/AppState.swift` (551 lines)

| Lines / member | Action |
|:---------------|:-------|
| `static var useRealHealthKit` (7) | Remove: HealthKit is always real through the provider |
| `syncStatus` (37), `sync()` (410–426), every `sync()` call (in `finishOnboarding`, `addMeal`, `addInsulin`, `addWatchMeal`, `addCheckIn`, `addSession`) | Remove |
| `activity`, `evaluateActivity(notify:)` and all calls, `whatHelps`, `learningMeals` | Remove (MLEngine output) |
| `insights` (39), `forecast`, `forecastTone` | Remove |
| `predictRise(for:)` | Remove |
| `health = HealthKitService()` (48), `loadHealth()`, `refreshHealthIfNeeded()` | Replace with `HealthDataProvider` |
| `link = WatchConnectivityManager()` (49), `addWatchMeal`, `handledWatchIDs`, `broadcast()` | Replace with `CompanionLink`; `broadcast` loses `SharedStore.save` |
| `motion = MotionService()` (50) | Remove: step counts come from `HealthDataProvider` |
| `database = LocalDatabase.shared` (51), `Persistence.load/save/clear`, `observe()`, `scheduleSave()`, `persisted()`, `apply(_:)` (470–551) | Replace with `LogRepository` |
| `NotificationService.shared.*` calls (configure, requestAuthorization, notifyIfNeeded, scheduleReminder, clearAll) | Replace with `NotificationScheduling` (reminders only; glucose activity alerts are removed with MLEngine) |
| `GlucoseMath.simulated(days: 7)` in `init`, `refreshClock`, `restart` | Remove: `points` starts empty and is filled from HealthKit |
| `connectWatch()`, `connectCGM()` fake `Task.sleep` delays (172–197) | Replace: both call `HealthDataProvider.requestAuthorization()`, then set the link state from the result |
| `MealPhotoStore.clear()` in `restart` | Remove |
| `-resetDemo` branch in `init` | Keep the launch argument; it clears the repository instead of three stores |
| `MealLog.previewToday` / `samples` in `init(preview:)` (146) | Keep: preview-only path |
| Stage, tab, sheet flags, profile, meals/insulin/check-in/session arrays, onboarding navigation, plan, `gmi` maths | Keep |

### 3.2 `Anurja1/Anurja/MLEngine.swift` (381 lines)

Remove the whole file: `DenseNetwork` (5–43), `MLEngine` (141–356), `Personaliser` (358–381), and the result types `RisePrediction`, `ActivityStatus`, `ActivityAction`, `ActivityRecommendation`, `FoodScore`, `FoodComparison`, `HabitEffect`, `WhatHelps` (47–137). Each result type is produced only by MLEngine, and its display blocks are removed in 3.6–3.8.

### 3.3 `Anurja1/Anurja/FoodLibrary.swift` (230 lines)

| Lines | Action |
|:------|:-------|
| 1–80: `FoodItem`, `FoodLibrary` (categories, item, defaultItem, search) | Keep; fix the header comment that mentions the server |
| 81–186: `FoodRecognizer` | Remove |
| 188–202: `CGImagePropertyOrientation(UIImage.Orientation)` | Remove (only `FoodRecognizer` uses it) |
| 204–230: `MealPhotoStore` | Remove |
| imports `CoreML`, `Vision`, `UIKit` | Remove |

`FoodLibraryData.swift` **stays** (80 foods, mostly Indian, with nutrients and GI). Only its "GENERATED by backend/ml/train.py" header changes. Phase 5 moves it to a versioned JSON resource.

### 3.4 `Anurja1/Anurja/FormCoach.swift` (470 lines)

| Lines | Action |
|:------|:-------|
| 9–162: `FormCheck` and `ExerciseKind.checks` (per-exercise angle thresholds) | Remove (rule tables for the 8 diabetes-programme exercises; Phase 6 `FormAnalyzer` keeps thresholds in the exercise library) |
| 164–310: `FormFeatures` extension, `FormSample`, `FormModel`, `FormModels` (Core ML + `MLUpdateTask`) | Remove |
| 312–373: `MealIdea`, `MealIdeas` | Remove |
| 375–454: `CoachAI`, `MealReasons` (FoundationModels) | Remove |
| 456–470: `ExerciseKind.englishName` | Remove (prompt text only) |

The file is deleted once these are gone.

### 3.5 `Anurja1/Anurja/Coach.swift` (1319 lines)

| Lines / type | Action |
|:-------------|:-------|
| 6–34 `BodyJoint`, 35–39 `PoseReading` | Keep (display types for the skeleton overlay) |
| 40–43 `PoseFrameHandling`, 44–68 `VisionPoseHandler` | Remove |
| 69–149 `ExerciseKind` extension (joint choice, `simulatedAngle`, camera tips) | Keep the camera-placement tips and titles; remove `simulatedAngle` |
| 150–165 `LockedExercise`, 166–278 `PoseCameraController` + delegate | Replace with `ExerciseDetectionService` |
| 279–315 `CameraPreview`, `PreviewHost` | Keep |
| 316–482 `RepCounter`, 488–558 `RepCounter.report` | Remove (rule-based counter tied to `FormCheck` / `FormModels`; Phase 6 `RepSegmenter` replaces it) |
| 483–487 `FormReport` | Keep (display type) |
| 559–737 `FormSummaryView` | Keep the set summary; remove the "Coach's note" (CoachAI), "Refuel ideas" (MealIdeas) and the correct-the-coach checkpoint list that calls `FormModels.personalise` (lines 569–570, 583–620, 622–700) |
| 738–762 `SimulatedPoseClock`, 763–773 `CoachMode` (demo/live) | Remove (simulated data in production) |
| 774–1062 `CoachScreen` | Keep; drop the demo segment and the simulated branches; read pose and reps from `ExerciseDetectionService`. While the Phase 3 stand-in is active it shows "Camera detection is not available yet" with manual rep entry. |
| 1063–1080 `StickFigure`, 1081–1300 `SkeletonOverlay` | Keep |
| 1302–1319 previews | Keep, fed by labelled preview data |

### 3.6 `Anurja1/Anurja/AddMealFlow.swift` (665 lines)

| Lines | Action |
|:------|:-------|
| 12, 50–58, 108–113 Camera option, `showCamera`, `fullScreenCover`; 165–180 recognition call (`FoodRecognizer.suggestions`) | Remove; "Add meal" opens the food library directly |
| 286, 300, 384–390, 460–500 `prediction`, `predictionCard`, `predictionKey`, `state.predictRise` | Remove |
| 518 `predictedRise: prediction?.rise` | Pass `nil` |
| 540 `MealPhotoStore.save` | Remove |
| 638–665 `ImagePicker` | Remove (no remaining caller) |
| Everything else: `FoodLibraryPicker`, `ReviewMealView` fields, `InsulinSheet` | Keep |

### 3.7 `Anurja1/Anurja/MealsView.swift` (423 lines)

| Lines | Action |
|:------|:-------|
| 8, 21, 182–295 `whatHelps` section ("What helps you", suggested snack, swaps, steady foods, habit chart, model footnote with `GeneratedModels.riseMAE`) | Remove |
| 143–146 meal thumbnail from `MealPhotoStore.load` | Remove (fall back to the existing symbol) |
| 297–423 `MealInsightSheet` and its preview | Remove (only shows `RuleInsightEngine` output) |
| Add-meal card, insulin card, carbs today, "How your meals landed" | Keep |

### 3.8 `Anurja1/Anurja/MainTabView.swift` (1033 lines)

| Lines | Action |
|:------|:-------|
| 11–14 `.sheet(item: $state.insightMeal) { MealInsightSheet }` and `AppState.insightMeal` | Remove |
| 187–188 targets read from `state.activity` | Use the fixed `GlucoseTargets` values already in `Profile.swift` |
| 220–226 `DoThisNextCard` usage; 376–450 `DoThisNextCard` | Remove (shows only `ActivityRecommendation`) |
| 533, 542–546 `WalkScreen` → `state.health` | Replace with `HealthDataProvider` |
| 728 `forecast:` argument, 817–832 forecast tone row, 907–927 `ForecastBanner`, the forecast series inside `GlucoseLineChart` (930, 938–959, 1021–1024) | Remove |
| Everything else (Home layout, Trends, charts, walk screen, quick add) | Keep |

### 3.9 `Anurja1/Anurja/ProfileView.swift` (279 lines)

| Lines | Action |
|:------|:-------|
| 151 "Activity suggestions" toggle (drives glucose activity alerts) | Remove, together with `UserProfile.activityAlerts` |
| 255 `state.sync()` on save | Remove |

### 3.10 `Anurja1/Anurja/Models.swift` (397 lines)

Keep everything. `MealLog`, `HabitCheckIn`, `CoachSession`, `HabitPlan` stay as value types behind `LogRepository`. Phase 5 adds the SwiftData models. Change only: `MealLog.samples` (300–308) becomes reachable from previews only. Its one production use (`AppState.learningMeals`) is removed in 3.1.

### 3.11 `Anurja1/Anurja/Profile.swift` (327 lines)

| Lines | Action |
|:------|:-------|
| 312–327 `SyncStatus` | Remove |
| 91 `UserProfile.activityAlerts` | Remove (see 3.9) |
| All other types | Keep |

### 3.12 `Anurja1/Shared/SharedModels.swift` (123 lines)

| Lines | Action |
|:------|:-------|
| 40–76 `GlucoseMath.simulated` and its helpers | Remove |
| 16–22 `GlucoseSnapshot.demo` | Keep, preview-only (watch and widget previews); label it as preview data |
| `GlucosePoint`, `GlucoseSnapshot`, array statistics, `MealFood` | Keep |

### 3.13 `Anurja1/Anurja/Onboarding.swift`

| Lines | Action |
|:------|:-------|
| 136 "Skip for now, use demo data" | Becomes "Skip for now", since demo data is gone |
| 120, 128 `connectWatch` / `connectCGM` | Unchanged call sites; behaviour changes in 3.1 |

### 3.14 Watch and widgets

| File | Action |
|:-----|:-------|
| `AnurjaWatch/AnurjaWatchApp.swift` | `WatchModel` drops `WatchConnectivityManager` and `SharedStore`, and gets snapshots and sends meals through `CompanionLink` |
| `AnurjaWidget/AnurjaWidget.swift` lines 15, 20 | `SharedStore.load()` → `nil`; the widget shows its existing empty state until Phase 4. Preview keeps `.demo`. |
| `AnurjaWatchWidget/AnurjaWatchWidget.swift` lines 15, 20 | Same |

### 3.15 Tests

`AnurjaUITests/FlowUITests.swift`: update the "Skip for now, use demo data" label. Remove any step that taps something deleted above. The test is run and the result reported.

---

## 4. Boundary protocols introduced in Phase 3

Each protocol has one temporary in-memory implementation, marked `// Temporary until Phase 5`, that **returns no data rather than fake data**. Phase 5 replaces each with the real one.

| Protocol | Replaces | Temporary behaviour |
|:---------|:---------|:--------------------|
| `HealthDataProvider` | `HealthKitService`, `MotionService` | Authorisation reports "not available"; queries return empty or `nil` |
| `LogRepository` | `LocalDatabase`, `Persistence` | Keeps logs in memory. **Logs do not survive an app relaunch until Phase 5.** |
| `NotificationScheduling` | `NotificationService` | Remembers the requested reminder; delivers nothing |
| `CompanionLink` | both `WatchConnectivityManager`s, `CompanionMessage` | Not connected; sends and receives nothing |
| `ExerciseDetectionService` | `PoseCameraController`, `VisionPoseHandler`, `RepCounter` | Reports "unavailable"; `CoachScreen` falls back to manual entry |

No `SyncService` in Phase 3: the only caller (`ProfileView` save) is removed, and CloudKit sync arrives in Phase 5 with its own protocol.

---

## 5. Not in this manifest (not backend): needs a separate yes or no

| Item | Recommendation |
|:-----|:---------------|
| Root `Anurja1.xcodeproj/`, `Anurja1/Anurja1App.swift`, `Anurja1/ContentView.swift` (Xcode template, second `@main`, iOS 27.0 target) | Delete |
| `Anurja1/tools/make_catalog.py` (Python that wrote Hindi/Tamil strings into the catalog; translations are already in the catalog) | Delete (breaks the Swift-only rule) |
| Uncommitted on-disk edits to `Anurja1/Shared/Localizable.xcstrings` (Xcode auto-extraction, +374/−120) | Commit them as a separate commit before Phase 3, because Phase 3 must edit the same file |

## 6. Secrets to rotate

None were found in the working tree or in git history.

## 7. What Phase 3 will report

Build of all five targets for the iOS Simulator and watchOS Simulator with the warning count (baseline is 0), the UI test result, and the final list of removed paths checked against this manifest.
