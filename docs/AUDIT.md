# Anurja: Phase 1 Audit

Read-only audit of the repository at tag `pre-anurja-rework` (commit `c6df5cf`), taken on branch `anurja-rework`. Nothing in the app was changed to produce this document.

## 0. Summary

The repository holds a **diabetes self-management app** (glucose, meals, insulin, walks) called Anurja, not a training app. Almost none of its domain matches the Anurja spec in `docs/ANURJA_SPEC.md`. What carries over is the visual design system, a set of reusable SwiftUI components, the nutrition logging flow with an Indian food library, the camera pose plumbing, a HealthKit read layer and the watch and widget target skeletons.

| Fact | Value |
|:-----|:------|
| Real Xcode project | `Anurja1/Anurja.xcodeproj` (generated from `Anurja1/project.yml` by XcodeGen) |
| Stray project | `Anurja1.xcodeproj` at repo root: the Xcode new-project template, compiles only `Anurja1App.swift` and `ContentView.swift`, deployment target iOS 27.0 |
| Swift sources (app + extensions + tests) | 41 files, about 8,000 lines |
| Python | `backend/` (FastAPI server + training), `Anurja1/tools/*.py` |
| Third-party Swift packages | **none** (no SPM, no CocoaPods, no Carthage) |
| Unit tests | **none** |
| UI tests | 1 file, `AnurjaUITests/FlowUITests.swift` |
| Committed secrets | **none found** (working tree and full git history scanned) |
| Baseline build | `xcodebuild -scheme Anurja` for iOS Simulator (iPhone 18 Pro Max, Xcode 27.2): **BUILD SUCCEEDED, 0 warnings, 0 errors**. Tests were not run in Phase 1. |
| Untracked data | `Anurja1/tools/foodvision/data/` is about **10 GB** of downloaded photos (git-ignored) |
| Uncommitted at audit time | `Anurja1/Shared/Localizable.xcstrings` (+374/−120 lines) and 3 Xcode user-state files. These are **not** in the tag. |

## 1. Targets, packages and frameworks

### 1.1 Targets (`Anurja1/Anurja.xcodeproj`)

| Target | Type | Platform | Bundle id | Purpose |
|:-------|:-----|:---------|:----------|:--------|
| Anurja | application | iOS 17.0, iPhone only, portrait, light mode only | `com.novotia.anurja` | Main app. Sources: `Anurja/` + `Shared/`. Embeds AnurjaWidget and AnurjaWatch. |
| AnurjaWidget | app extension (WidgetKit) | iOS 17.0 | `com.novotia.anurja.widget` | Home and Lock Screen glucose widget |
| AnurjaWatch | application | watchOS 10.0 | `com.novotia.anurja.watchkitapp` | Glucose glance and "I ate" button. Embeds AnurjaWatchWidget. |
| AnurjaWatchWidget | app extension (WidgetKit) | watchOS 10.0 | `com.novotia.anurja.watchkitapp.widget` | Watch complication for glucose |
| AnurjaUITests | UI test bundle | iOS 17.0 | `com.novotia.anurja.uitests` | Onboarding and tab walkthrough |

Project settings: Swift 5 language mode, `SWIFT_STRICT_CONCURRENCY = minimal`, automatic signing with no team set, string catalogs on, `en`, `hi`, `ta` localisations.

### 1.2 Stray root project (`Anurja1.xcodeproj`)

One target, `Anurja1` (bundle id `Anurja1.Anurja1`, iOS **27.0**, iPhone + iPad). Its synchronized folder excludes every real source file, so it builds only the template `Anurja1App.swift` + `ContentView.swift`. It also holds a file reference to `Anurja.xcodeproj`. Not backend; dead weight that two `@main` types make confusing.

### 1.3 Apple frameworks in use

| Framework | Where | Role |
|:----------|:------|:-----|
| SwiftUI, UIKit | all views | Presentation |
| Combine | `AppState` | Save debouncing via `objectWillChange` |
| Charts | `MainTabView`, `MealsView`, `SparklineChart` | Glucose and rise charts |
| WidgetKit | `AppState`, widgets, watch | Timeline reloads, widgets |
| HealthKit | `HealthKitService`, `MainTabView` (WalkScreen) | Read glucose, steps, energy, sleep, heart rate, distance |
| CoreMotion | `Services.swift` (`MotionService`) | `CMPedometer` step counting, motion activity |
| UserNotifications | `Services.swift` (`NotificationService`) | Local alerts and reminders |
| WatchConnectivity | both `WatchConnectivityManager.swift` | Phone ↔ watch snapshot and meal messages |
| SQLite3 (C library) | `LocalDatabase.swift` | On-device record store |
| CoreML | `FoodLibrary.swift`, `FormCoach.swift` | Food photo classifier, form models, `MLUpdateTask` personalisation |
| Vision | `FoodLibrary.swift`, `Coach.swift` | Image feature print, `VNDetectHumanBodyPoseRequest` |
| AVFoundation | `Coach.swift` | Front camera capture for the exercise coach |
| simd | `FormFeatures.swift`, `FormCoach.swift` | Joint geometry |
| FoundationModels (iOS 26+, `#if canImport`) | `FormCoach.swift` (`CoachAI`) | On-device LLM text for coach notes and meal reasons |

### 1.4 Third-party dependencies

| Dependency | Where | Backend only? |
|:-----------|:------|:--------------|
| *(none in the app)* | | |
| fastapi, uvicorn, pydantic, scikit-learn, numpy, joblib, httpx, pytest | `backend/requirements.txt` | Yes |
| coremltools 9.0, scikit-learn 1.5.2 (via `uv run`, README only) | `Anurja1/tools/foodvision/train.py` | Yes (training tooling) |

## 2. File classification

FRONTEND = keep and restyle. BACKEND = delete. SHARED = split (presentation kept, backend removed). Lines are current line counts.

### 2.1 iPhone app (`Anurja1/Anurja/`)

| File | Lines | Class | Reason |
|:-----|------:|:------|:-------|
| `APIClient.swift` | 244 | BACKEND | URLSession client for the FastAPI server, DTOs, `serverURL` in UserDefaults |
| `LocalDatabase.swift` | 153 | BACKEND | Hand-written SQLite store with `synced` flags; spec requires SwiftData |
| `Persistence.swift` | 43 | BACKEND | JSON snapshot of app state in Application Support |
| `Services.swift` | 141 | BACKEND | `NotificationService` (local alerts, glucose-driven) and `MotionService` (pedometer) |
| `HealthKitService.swift` | 115 | BACKEND | HealthKit reads; to be rebuilt behind `HealthDataProvider` |
| `WatchConnectivityManager.swift` | 69 | BACKEND | Phone side of WCSession sync |
| `MLEngine.swift` | 381 | SHARED | `DenseNetwork`, `MLEngine`, `Personaliser` are backend (glucose-rise and activity models trained in Python on synthetic data). Result types `ActivityRecommendation`, `ActivityStatus`, `ActivityAction`, `WhatHelps`, `FoodScore`, `FoodComparison`, `HabitEffect`, `RisePrediction` are read by views. |
| `GeneratedModel.swift` | 99 | BACKEND | Weights written by `backend/ml/train.py`; synthetic training data |
| `InsightEngine.swift` | 108 | SHARED | `RuleInsightEngine` is diabetes rule logic (backend); `MealInsight`, `InsightItem`, `InsightProviding` are display types |
| `Forecast.swift` | 66 | SHARED | `GlucoseForecast` prediction logic (backend); `ForecastTone` colours/labels (frontend) |
| `FoodLibrary.swift` | 230 | SHARED | `FoodItem` + `FoodLibrary.search/categories` are kept data and lookup; `FoodRecognizer` (Core ML photo service) and `MealPhotoStore` (file persistence) are backend |
| `FoodLibraryData.swift` | 88 | SHARED (data) | 80 foods with nutrients, mostly Indian. Generated by Python from `backend/data/foods.json`. The data is useful to spec 4.1/11.2; the generator is backend. |
| `FoodModels/FoodClassifier.mlmodel` | 209 KB | BACKEND | Food photo classifier trained by Python tooling; the spec does not call for photo recognition |
| `FormCoach.swift` | 470 | SHARED | `FormCheck` definitions per exercise (logic used by UI); `FormModel`/`FormModels` (Core ML loading + `MLUpdateTask`), `MealIdeas`, `CoachAI` (FoundationModels) are backend |
| `FormFeatures.swift` | 40 | BACKEND | Pose feature vector for the form models; superseded by Phase 6 `FeatureExtractor` |
| `FormModels/Form*.mlmodel` (5 files) | ~6 KB each | BACKEND | Form-checkpoint models trained by `tools/formcoach` on UI-PRMD (real, PDDL) |
| `Coach.swift` | 1319 | SHARED | Views (`CoachScreen`, `FormSummaryView`, `SkeletonOverlay`, `StickFigure`, `CameraPreview`, `PreviewHost`) are frontend. `PoseCameraController`, `VisionPoseHandler`, `PoseFrameHandling`, `RepCounter`, `LockedExercise` are capture/detection services. `SimulatedPoseClock` and the "demo" mode are simulated data in a production path. |
| `AppState.swift` | 551 | SHARED | UI state (stage, tab, sheets, links) is frontend. Owns and calls every backend service: `HealthKitService`, `WatchConnectivityManager`, `MotionService`, `LocalDatabase`, `Persistence`, `SharedStore`, `NotificationService`, `APIClient`, `MLEngine`, `GlucoseMath.simulated`. |
| `Models.swift` | 397 | SHARED | UI enums (`Stage`, `AppTab`, `LinkState`, meal/feeling/effort options, `ExerciseKind` titles) are frontend; `MealLog`, `HabitCheckIn`, `CoachSession`, `HabitPlan` are Codable records persisted by `LocalDatabase`/`Persistence` and serialised by `APIClient`. `MealLog.samples` is sample data used outside previews (`AppState.learningMeals`). |
| `Profile.swift` | 327 | SHARED | `UserProfile`, `Allergy`, `GlucoseTargets`, `TimeRange`, peak helpers are domain/display; `SyncStatus` is backend-only; `InsulinLinker`, `InsulinLog`, `InsulinType`, `Medicine` are diabetes-specific |
| `AnurjaApp.swift` | 77 | FRONTEND | App entry, root view, keyboard dismisser; forces light mode |
| `MainTabView.swift` | 1033 | FRONTEND (1 boundary) | Tabs, Home, Trends, Walk screen, charts. `WalkScreen` calls `state.health.requestAccess/sum/latestHeartRate` directly (lines 533–546). |
| `MealsView.swift` | 423 | FRONTEND (2 boundaries) | Meals tab and insight sheet. Reads `MealPhotoStore.load` (line 143) and `GeneratedModels.riseMAE` (line 288). |
| `AddMealFlow.swift` | 665 | FRONTEND (3 boundaries) | Add meal, food picker, review, insulin sheet, image picker. Calls `FoodRecognizer.suggestions` (172), `state.predictRise` (387), `MealPhotoStore.save` (540). |
| `HabitsView.swift` | 55 | FRONTEND | Train tab container |
| `Onboarding.swift` | 863 | FRONTEND | Seven onboarding pages and field components; "Connect" uses `AppState.connectWatch/connectCGM`, which fake a connection with a sleep |
| `ProfileView.swift` | 279 | FRONTEND (1 boundary) | Me page and edit sheet; calls `state.sync()` on save (255) |
| `Theme.swift` | 425 | FRONTEND | Design system: scaled fonts, `FlowLayout`, buttons, chips, option rows, segmented tabs, backgrounds, header, disclaimer, stepper |
| `PreviewData.swift` | 9 | FRONTEND | Preview-only `AppState(preview: true)` |
| `Info.plist`, `Anurja.entitlements`, `PrivacyInfo.xcprivacy` | | SHARED (config) | See section 3 |
| `Assets.xcassets` | | FRONTEND | App icon, accent colour |

### 2.2 Shared module (`Anurja1/Shared/`, compiled into all four app targets)

| File | Lines | Class | Reason |
|:-----|------:|:------|:-------|
| `SharedStore.swift` | 43 | BACKEND | App Group file + UserDefaults persistence of the glucose snapshot |
| `CompanionMessage.swift` | 57 | BACKEND | WatchConnectivity wire format and `WatchConnectivityManaging` protocol |
| `SharedModels.swift` | 123 | SHARED | `GlucosePoint`, `GlucoseSnapshot` and array statistics are display models; `GlucoseMath.simulated` is a fake glucose generator used in production (`AppState`); `GlucoseSnapshot.demo` is preview data; `MealFood` is the watch "I ate" payload |
| `Palette.swift` | 25 | FRONTEND | Brand colours |
| `SparklineChart.swift` | 35 | FRONTEND | Reusable sparkline |
| `Localizable.xcstrings` | | FRONTEND | Strings for en, hi, ta |

### 2.3 Watch, widgets, tests

| File | Class | Reason |
|:-----|:------|:-------|
| `AnurjaWatch/AnurjaWatchApp.swift` | SHARED | `WatchModel` wires `WatchConnectivityManager` + `SharedStore` (backend); app entry is frontend |
| `AnurjaWatch/WatchConnectivityManager.swift` | BACKEND | Watch side of WCSession |
| `AnurjaWatch/WatchHomeView.swift` | FRONTEND | Glucose glance UI and "I ate" sheet |
| `AnurjaWatch/Info.plist`, `.entitlements`, `Assets.xcassets` | config | App Group only |
| `AnurjaWidget/AnurjaWidget.swift` | SHARED | `GlucoseProvider` reads `SharedStore` (backend); widget declaration is frontend |
| `AnurjaWidget/GlucoseEntryView.swift` | FRONTEND | Widget UI |
| `AnurjaWatchWidget/AnurjaWatchWidget.swift` | SHARED | Provider reads `SharedStore`; complication views are frontend |
| `AnurjaUITests/FlowUITests.swift` | FRONTEND (test) | Tests the diabetes onboarding; will not survive the Anurja flow unchanged |

### 2.4 Outside the app targets

| Path | Class | Reason |
|:-----|:------|:-------|
| `backend/` (FastAPI app, SQLite db, sklearn training, joblib models, `data/foods.json`, pytest) | BACKEND | Server and model training. Python, which the hard rules forbid. |
| `backend/.pytest_cache/` (untracked) | BACKEND | Test cache |
| `Anurja1/tools/foodvision/*.py`, `ExtractFeatures.swift`, `report.json`, `openimages_credits.csv`, `__pycache__/` (tracked .pyc) | BACKEND | Food photo training pipeline |
| `Anurja1/tools/foodvision/data/` (untracked, ~10 GB) | BACKEND | Downloaded training photos |
| `Anurja1/tools/formcoach/*.swift`, `report.json` | BACKEND | Form model trainer (Swift, custom protobuf writer, not Create ML) |
| `Anurja1/tools/build_preview.py`, `preview_template.html`, `Anurja - app preview.html`, `Anurja – iPhone preview.html` | BACKEND-derived | HTML previews baked from backend model weights by Python |
| `Anurja1/tools/make_catalog.py` | Non-Swift tooling | Generates Hindi/Tamil strings into the catalog; frontend purpose but Python |
| `Anurja1/project.yml` | config | XcodeGen source for the real project; must be kept in step with the `.xcodeproj` |
| `Anurja1/README.md` | docs | Describes the diabetes app and the server |
| `Anurja1.xcodeproj/`, `Anurja1/Anurja1App.swift`, `Anurja1/ContentView.swift` | Dead template | Not backend. Listed for your decision only. |
| `.claude/worktrees/train-tab-daily-plan-474a55/` | Git worktree | Separate checkout of branch `claude/train-tab-daily-plan-474a55`; not part of this branch |

## 3. Network calls, secrets, entitlements, plist keys

### 3.1 Network calls

| Caller | Call | Backend only? |
|:-------|:-----|:--------------|
| `APIClient.sync` (from `AppState.sync`) | `POST {server}/api/users/{id}/sync` | Yes |
| `APIClient.predictRise` (from `AppState.predictRise`) | `POST {server}/api/ml/predict-rise` | Yes |
| `APIClient.health` | `GET {server}/health` (defined, never called) | Yes |
| Default server | `http://localhost:8000`, overridable in UserDefaults key `anurja.serverURL` (no UI field found for it in `ProfileView`) | Yes |
| `tools/foodvision/prepare.py` | Hugging Face dataset API | Yes (tooling) |
| `tools/foodvision/openimages.py` | Google Cloud Storage (Open Images) | Yes (tooling) |
| `tools/foodvision/commons.py` | Wikimedia Commons API | Yes (tooling) |
| `tools/formcoach/TrainFormModel.swift` | `raw.githubusercontent.com` mirror of UI-PRMD | Yes (tooling) |

The app makes no other network calls. Food recognition, form models and `CoachAI` all run on the device.

### 3.2 Secrets and keys

None. Scanned the working tree and every commit (`git log -p --all`) for API keys, tokens, passwords, private keys and common key formats. `commons.py` contains only a placeholder contact (`https://your.site`). **Nothing to rotate.**

### 3.3 Entitlements

| Target | Entitlement | Used by | Backend only? |
|:-------|:------------|:--------|:--------------|
| Anurja | `com.apple.developer.healthkit` | `HealthKitService`, WalkScreen | No: spec needs HealthKit. Keep. |
| All four | `com.apple.security.application-groups` = `group.com.novotia.anurja` | `SharedStore` (widget/watch snapshot) | No: widgets and Live Activities will still need a shared container. Keep. |

Missing for the spec (added in later phases, listed here for completeness): `healthkit.background-delivery`, HomeKit, NFC tag reading, iCloud/CloudKit, Sign in with Apple, push notifications, Bluetooth background mode.

### 3.4 Info.plist usage strings and keys (Anurja target)

| Key | Current purpose | Backend only? |
|:----|:----------------|:--------------|
| `NSAppTransportSecurity › NSAllowsLocalNetworking` | Talk to the local FastAPI server | **Yes: remove** |
| `NSLocalNetworkUsageDescription` | "syncs your logs with your own Anurja server" | **Yes: remove** |
| `NSCameraUsageDescription` | Meal photos and exercise form | No: camera detection needs it. Reword. |
| `NSPhotoLibraryUsageDescription` | Choose a meal photo | Tied to meal-photo recognition (being removed). Remove unless progress photos (spec 7.2) keep it. |
| `NSHealthShareUsageDescription` | Glucose, steps, heart rate, sleep | No: keep and reword for training data |
| `NSMotionUsageDescription` | Step counting after meals | No: keep and reword (watch motion, steps) |
| `UIUserInterfaceStyle = Light` | Forces light mode | Frontend; spec requires dark mode, change in Phase 4 |
| `UISupportedInterfaceOrientations` portrait only | | Frontend; iPad needs all orientations, Phase 4 |
| `ITSAppUsesNonExemptEncryption = false` | | Keep |

Not present but required later: `NSHealthUpdateUsageDescription` (writing workouts), `NSHomeKitUsageDescription`, `NFCReaderUsageDescription`, `NSBluetoothAlwaysUsageDescription`, `NSSupportsLiveActivities`.

`PrivacyInfo.xcprivacy`: declares UserDefaults (CA92.1) only, no collected data types. Must be rewritten in Phase 5 (health and fitness data, camera, and so on).

Watch and widget plists contain no usage strings.

## 4. Dependency graph: frontend → backend

Arrows show direct calls or type references. Everything except four view call sites goes through `AppState`.

```
AnurjaApp ──> AppState
                │
                ├──> APIClient ───────────> LocalDatabase (unsynced/markSynced), MealDTO
                ├──> LocalDatabase
                ├──> Persistence (PersistedState)
                ├──> SharedStore ─────────> GlucoseSnapshot
                ├──> WatchConnectivityManager ─> CompanionMessage
                ├──> HealthKitService
                ├──> MotionService
                ├──> NotificationService ─> ActivityRecommendation
                ├──> MLEngine ────────────> GeneratedModels, Personaliser, FoodLibrary
                ├──> RuleInsightEngine (InsightProviding)
                ├──> GlucoseForecast
                ├──> GlucoseMath.simulated   (fake data in production path)
                └──> MealPhotoStore.clear

Views reading AppState backend-backed state:
  HomeView / DoThisNextCard / ForecastBanner ─> state.activity, state.forecast(Tone), state.points
  TrendsView ─> state.points, GlucosePeak helpers
  MealsView ─> state.whatHelps (MLEngine), state.insights (RuleInsightEngine)
  ProfileView / EditProfileSheet ─> state.sync()
  OnboardingFlow / ConnectView ─> state.connectWatch / connectCGM (simulated delays)

Views calling backend types directly (must move behind protocols in Phase 3):
  WalkScreen (MainTabView.swift:533–546) ──> state.health: HealthKitService
  AddMealFlow.swift:172 ──> FoodRecognizer.suggestions
  AddMealFlow.swift:387 ──> state.predictRise ──> APIClient / MLEngine
  AddMealFlow.swift:540 ──> MealPhotoStore.save
  MealsView.swift:143   ──> MealPhotoStore.load
  MealsView.swift:288   ──> GeneratedModels.riseMAE
  CoachScreen (Coach.swift) ──> PoseCameraController ─> VisionPoseHandler (Vision)
                           ──> RepCounter ─> FormModels (Core ML) , FormFeatures
                           ──> MealIdeas, CoachAI (FoundationModels)
                           ──> FormModels.personalise (MLUpdateTask)

Watch:   WatchHomeView ─> WatchModel ─> WatchConnectivityManager, SharedStore
Widgets: GlucoseWidgetEntry <─ GlucoseProvider ─> SharedStore
         WatchComplicationView <─ WatchGlucoseProvider ─> SharedStore
Tests:   FlowUITests ─> launch arg -resetDemo ─> Persistence/SharedStore/LocalDatabase.clear
```

## 5. Existing screens and their Anurja equivalents

| Existing screen (file) | What it does now | Anurja spec equivalent | Verdict |
|:-----------------------|:-----------------|:-----------------------|:--------|
| WelcomeView (Onboarding) | Brand splash, "Begin your journey" | First launch, 7.1 | Restyle and reword |
| ConnectView (Onboarding) | Fake Watch + CGM connect, "use demo data" | Health permissions; Connected devices, 9.4 | Rebuild on real HealthKit authorisation |
| AboutYouView + AboutYouFields | Name, age, height, weight, BMI | Everyday onboarding basics, 7.1 | Reuse fields |
| AllergiesView + AllergyFields | Food allergies | Nutrition preferences / guardrails, 7.4 | Reuse in nutrition settings |
| InsulinQuestionView, MedicinesView, InsulinFields, MedicineFields | Insulin type, prescriptions | Pre-exercise health questionnaire, 7.1 (conditions only, no dosing) | Replace with questionnaire |
| AllSetView | Summary, finish | Onboarding finish + starter plan, 7.1 | Rework |
| *(none)* | | Goal, experience, schedule, equipment questions, 7.1; Athlete/sport choice, 5 | New |
| HomeView, DoThisNextCard, ForecastBanner, GlucoseLineChart | Glucose now, time in range, activity suggestion, steps, calories | Today screen 7.2 / Morning check-in 4.1 (readiness, sleep, RHR, HRV, session) | Rebuild content, reuse card layout |
| TrendsView, RangePicker | Glucose trend with 12 h/24 h/1 w zoom, peaks | Vitals trends, 4.1 and 11.4 (HR, BP, glucose vs baseline) | Generalise to several vitals |
| MealsView, MealInsightSheet | Carbs today, meal rises, "what helps" | Nutrition logging and hydration, 4.1 / 11.2 | Reuse layout; drop glucose-rise model |
| AddMealFlow, FoodLibraryPicker, ReviewMealView, ImagePicker | Camera or library, review, portion | Meal logging with food database, saved meals, barcode scan | Reuse picker and review; replace camera recognition with barcode scan |
| InsulinSheet | Log insulin units | none | Remove |
| HabitsView (Train tab) | Next step, walk plan, 8 coached exercises | Today's workout, programs, training types, 6 and 7.2 | Rebuild |
| WalkScreen | Live walk: steps, distance, kcal, HR | Workout record screen, distance-and-pace mode, 10.1/10.2 | Generalise into the live workout screen |
| CoachScreen, SkeletonOverlay, StickFigure, CameraPreview | Front camera, Vision skeleton, rep counting, demo mode | Camera detection: live pose overlay, full-body check, 8.6 | Reuse overlay and preview; replace engine with MediaPipe; remove demo mode |
| FormSummaryView | Set summary with corrections | Set confirmation and correction, 8.6 | Reuse pattern |
| ProfileView, EditProfileSheet | Profile, targets, devices, notifications | Profile, Connected devices, privacy and consent, notification settings | Rework |
| QuickAddActions / QuickAddButton | "+" for meal, insulin, walk | Quick log (workout, meal, water) | Reuse |
| WatchHomeView | Glucose glance, "I ate" | Watch companion: live HR, set logging, rest timer, 9.1 | Rebuild |
| GlucoseWidgetEntry, WatchComplicationView | Glucose number + sparkline | Readiness / next session widgets and complications, 9.1 | Rebuild content, reuse layout |
| *(none)* | | iPad coach dashboard, squad overview, compare, plan builder, review mode, 4.2 | New |
| *(none)* | | Sport library, training types, programs, equipment and exercise library, QR/NFC, 5, 6, 8 | New |
| *(none)* | | Readiness score, alerts, Home view scenes and conditions, Live Activities, App Intents, consent, minors | New |

Reusable design system (keep): `Theme.swift` components, `Palette.swift`, `SparklineChart`, `CreamBackground`/`WarmBackground`, `ScreenHeader`, `PrimaryButton`, `Chip`, `OptionRow`, `SegmentedTabs`, `StepperRow`, `FlowLayout`, `scaledFont` (Dynamic Type), `anurjaCard`.

## 6. Observations that affect later phases

1. **Two `@main` app projects.** The root `Anurja1.xcodeproj` is the Xcode template with iOS 27.0 as deployment target. It is not backend, so it is not in the Phase 2 manifest unless you ask.
2. **`project.yml` and the `.xcodeproj` must stay in step.** The checked-in `.xcodeproj` is XcodeGen output with explicit file lists, so every add or remove has to land in both, or XcodeGen has to be dropped. The choice will be recorded in DECISIONS.md in Phase 3.
3. **Fake data in production paths**: `GlucoseMath.simulated` (always used unless `AppState.useRealHealthKit` is flipped in code), `connectWatch/connectCGM` sleeps, `SimulatedPoseClock` demo mode, `MealLog.samples` used by `learningMeals`. All break the "no mock in production" rule and are listed for removal.
4. **Existing on-device ML.** The glucose-rise and activity networks were trained on synthetic data, and the food classifier and form models came from Python and custom Swift pipelines. None is the Create ML exercise recogniser the spec asks for. The UI-PRMD form models were trained on real data, but the brief says form analysis should be rule-based (`FormAnalyzer`), so they are slated for removal.
5. **Swift language mode 5 with minimal concurrency checking.** Phase 4 or 5 will move to Swift 6 mode with complete checking, which will surface new diagnostics. The zero-warnings rule then applies.
6. **No unit tests exist**, so Phase 3 can only report the UI test and the build.
7. **iPhone only, portrait only, light only.** iPad, rotation and dark mode are all Phase 4 work.
8. **Uncommitted string-catalog edits** exist on disk. They are not in the `pre-anurja-rework` tag. I have left them uncommitted and unmodified.
