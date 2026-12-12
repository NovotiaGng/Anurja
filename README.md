
<div align="center">

# ANURJA

### Train Smarter. Understand Better. Perform Stronger.

**A unified training intelligence and health monitoring ecosystem.**

Built for athletes, coaches, trainers, and everyday fitness enthusiasts.

<br/>

[![Platform](https://img.shields.io/badge/Platform-iOS%20%7C%20iPadOS%20%7C%20watchOS-007AFF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/)
[![Language](https://img.shields.io/badge/Language-Swift-orange?style=for-the-badge&logo=swift&logoColor=white)](https://www.swift.org/)
[![Framework](https://img.shields.io/badge/Framework-SwiftUI-blue?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![License](https://img.shields.io/badge/License-Proprietary-lightgrey?style=for-the-badge)](#)

<br/>

[Overview](#-overview) ·
[Features](#-features) ·
[Architecture](#-architecture) ·
[Installation](#-getting-started) ·
[Documentation](#-documentation)

</div>

---

## Overview

Anurja is a native Apple ecosystem application designed to bring training, performance analytics, nutrition, health monitoring, and exercise intelligence into a unified platform.

Unlike conventional fitness tracking applications, Anurja combines personal training intelligence, wearable data, camera-based exercise detection, and coach collaboration to provide a more comprehensive understanding of physical performance.

The platform supports both everyday fitness users and structured athletic training environments.

### The Ecosystem

<table>
<tr>
<td align="center" width="25%">
<img src="https://img.shields.io/badge/iPhone-000000?style=for-the-badge&logo=apple&logoColor=white" /><br/>
<b>iPhone</b><br/>
<sub>Daily training and monitoring</sub>
</td>
<td align="center" width="25%">
<img src="https://img.shields.io/badge/iPad-000000?style=for-the-badge&logo=apple&logoColor=white" /><br/>
<b>iPad</b><br/>
<sub>Advanced coaching dashboard</sub>
</td>
<td align="center" width="25%">
<img src="https://img.shields.io/badge/Watch-000000?style=for-the-badge&logo=apple&logoColor=white" /><br/>
<b>Apple Watch</b><br/>
<sub>Live workout monitoring</sub>
</td>
<td align="center" width="25%">
<img src="https://img.shields.io/badge/Widgets-000000?style=for-the-badge&logo=apple&logoColor=white" /><br/>
<b>Widgets</b><br/>
<sub>Live activities and complications</sub>
</td>
</tr>
</table>

---

## Features

### 01. Training Intelligence

- Personalized training programs.
- Sport-specific exercise libraries.
- Exercise substitutions and equipment tracking.
- Seven workout logging modes.
- Personal records and workout history.
- Planned versus completed workout analysis.

### 02. Exercise Detection

- Camera-based repetition counting.
- MediaPipe Pose Landmarker integration.
- Joint angle analysis.
- Exercise form cues.
- Watch-based motion streaming.
- Exercise classification using Core ML.
- Dedicated data collection and model training pipeline.

### 03. Readiness and Recovery

- Personalized readiness calculations.
- Sleep, HRV and resting heart rate monitoring.
- 28-day individual baselines.
- Acute versus chronic training load.
- Workout intensity analysis.
- Data quality indicators.

### 04. Nutrition Management

- Energy and protein guidance.
- Meal logging and food search.
- Meal favourites.
- Hydration tracking.
- Daily nutritional overview.

### 05. Performance Analytics

- Weekly training load.
- Personal health baselines.
- Vital measurements.
- Performance trends.
- Training progress visualization.

### 06. Coach Ecosystem

- Coach and athlete collaboration.
- Squad management.
- Athlete comparison.
- Training plan builder.
- Filtered health and training summaries.
- CloudKit-powered sharing.

### 07. Apple Ecosystem Integration

- Apple Health and HealthKit.
- Apple Watch workout sessions.
- HomeKit environment monitoring.
- NFC and QR equipment identification.
- Bluetooth heart rate sensors.
- Live Activities and widgets.
- iCloud synchronization.
- Sign in with Apple.

---

## Architecture

Anurja follows a modular architecture with a shared Swift package responsible for core business logic, models, training intelligence, and service protocols.

### System Architecture

```mermaid
flowchart TB
    subgraph APP["Anurja Ecosystem"]
        IPHONE["iPhone Application"]
        IPAD["iPad Application"]
        WATCH["Apple Watch Application"]
        WIDGET["Widgets and Live Activities"]
    end

    subgraph CORE["AnurjaKit - Shared Swift Package"]
        MODELS["Models and Data"]
        TRAINING["Training Engine"]
        READINESS["Readiness Engine"]
        DETECTION["Exercise Detection"]
        STORE["SwiftData Storage"]
    end

    subgraph SERVICES["Platform Services"]
        HEALTH["HealthKit"]
        CLOUD["CloudKit"]
        HOME["HomeKit"]
        DEVICE["Bluetooth / NFC / QR"]
        CAMERA["Camera / MediaPipe"]
        ML["Core ML"]
    end

    IPHONE --> CORE
    IPAD --> CORE
    WATCH --> CORE
    WIDGET --> CORE

    CORE --> SERVICES

    HEALTH <--> CLOUD
    CAMERA --> DETECTION
    ML --> DETECTION
    DETECTION --> TRAINING
```

### Technology Stack

| Category | Technologies |
|---|---|
| Language | Swift |
| UI Framework | SwiftUI |
| Architecture | Modular Swift Package |
| Persistence | SwiftData |
| Health Integration | HealthKit |
| Cloud Synchronization | CloudKit, CKSyncEngine |
| Authentication | Sign in with Apple |
| Machine Learning | Core ML |
| Pose Estimation | MediaPipe Pose Landmarker |
| Camera Processing | AVFoundation |
| Device Connectivity | CoreBluetooth |
| NFC | Core NFC |
| QR Scanning | VisionKit |
| Smart Home | HomeKit |
| Watch Integration | WatchKit, HealthKit |
| Testing | XCTest |
| Code Quality | SwiftLint |

---

## Project Structure

```text
Anurja/
│
├── AnurjaKit/
│   ├── Sources/
│   │   └── AnurjaKit/
│   │       ├── Models
│   │       ├── Store.swift
│   │       ├── Readiness.swift
│   │       ├── Normalization.swift
│   │       ├── Detection.swift
│   │       ├── PoseFeatures
│   │       ├── RepCounting
│   │       └── DetectionSession
│   │
│   └── Tests/
│       └── AnurjaKitTests/
│
├── Anurja/
│   ├── AnurjaApp
│   ├── RootView
│   ├── AppModel
│   │
│   ├── Extensions/
│   ├── Features/
│   │   ├── Today/
│   │   ├── Train/
│   │   ├── Workout/
│   │   ├── Detection/
│   │   ├── Nutrition/
│   │   ├── Trends/
│   │   ├── Profile/
│   │   ├── Coach/
│   │   └── Onboarding/
│   │
│   ├── Services/
│   ├── Utils/
│   └── Resources/
│
├── AnurjaWidget/
│
├── AnurjaWatch/
│
├── AnurjaWatchWidget/
│
├── Shared/
│   ├── HealthKitProvider.swift
│   ├── WatchLink.swift
│   └── Localizable.xcstrings
│
├── Tools/
│   └── AnurjaModelTrainer/
│
├── docs/
│   ├── ANURJA_SPEC.md
│   ├── DECISIONS.md
│   └── APP_STORE_READINESS.md
│
├── Podfile
├── .swiftlint.yml
└── README.md
```

---

## Application Workflow

```mermaid
flowchart TD
    A["Welcome"] --> B{"Choose Experience"}
    B --> C["Everyday Fitness"]
    B --> D["Athlete"]

    C --> E["Goal Selection"]
    D --> F["Sport Selection"]

    E --> G["Personal Information"]
    F --> G

    G --> H["Experience and Schedule"]
    H --> I["Health Screening"]

    I --> J{"Any Health Concerns?"}
    J -->|Yes| K["Recommend Doctor Advice"]
    J -->|No| L["Privacy and Permissions"]
    K --> L

    L --> M["Continue with Apple / Skip"]
    M --> N["Personalized Plan Ready"]
    N --> O["Today Dashboard"]
```

### Navigation Structure

| Platform | Navigation |
|---|---|
| iPhone | Today, Train, Nutrition, Trends |
| iPad | Sidebar, Profile, Coach Dashboard |
| Apple Watch | Workout, Set Logging, Rest Timer, Readiness |
| Widgets | Home Screen, Lock Screen, Live Activities |

---

## Data and Intelligence Services

| Service | Implementation | Technology |
|---|---|---|
| Data Storage | Versioned local persistence | SwiftData |
| Readiness | Personalized baseline calculations | Pure Swift |
| Training Load | Acute and chronic load analysis | Pure Swift |
| Wearable Data | Normalization and deduplication | Swift |
| Health | Health data synchronization | HealthKit |
| Cloud | Private database and coach sharing | CloudKit |
| Exercise Detection | Pose estimation and repetition counting | MediaPipe |
| Classification | Exercise classification | Core ML |
| Device Connectivity | Heart rate and equipment integration | Bluetooth |
| Environment | Rooms, sensors and scenes | HomeKit |
| Equipment | QR and NFC identification | VisionKit / Core NFC |
| Notifications | Local notifications and quiet hours | UserNotifications |

---

## Machine Learning Pipeline

Anurja includes a dedicated macOS model training package.

The model trainer processes recordings collected through the application's exercise data collection mode.

### Pipeline

```mermaid
flowchart LR
    A["Camera / Watch Recordings"] --> B["Data Collection"]
    B --> C["Pose Feature Extraction"]
    C --> D["Model Training"]
    D --> E["Leave-One-Person-Out Evaluation"]
    E --> F["Core ML Model"]
    F --> G["Anurja Exercise Detection"]
```

### Train the Model

```bash
cd Tools/AnurjaModelTrainer

swift run AnurjaModelTrainer train \
  --data <recordings-folder> \
  --output <output-folder> \
  --version 1.0
```

Generated outputs:

- `AnurjaExerciseClassifier.mlmodel`
- `MODEL_CARD.md`

Add the generated model to the Anurja target to enable automatic exercise classification.

### Generate Synthetic Data

```bash
swift run AnurjaModelTrainer synthesize \
  --output <output-folder>
```

Synthetic data is intended for pipeline testing. Models trained exclusively on synthetic recordings are marked as unsuitable for release.

---

## Getting Started

### Prerequisites

| Requirement | Version |
|---|---|
| macOS | Compatible with Xcode 26 |
| Xcode | 26 or later |
| iOS Deployment Target | iOS 17 |
| watchOS Deployment Target | watchOS 10 |
| Swift | Version supported by the project toolchain |
| CocoaPods | Required for MediaPipe |

### 1. Clone the Repository

```bash
git clone <repository-url>
cd Anurja
```

### 2. Install Dependencies

```bash
pod install
```

### 3. Open the Workspace

```bash
open Anurja.xcworkspace
```

### 4. Configure Signing

Set your Development Team for all four targets in Xcode.

Enable the required capabilities:

- App Groups
- HealthKit
- iCloud and CloudKit
- Push Notifications
- Sign in with Apple
- HomeKit
- NFC Tag Reading

### 5. Build and Run

Select the Anurja scheme, choose an iPhone or iPad simulator, and build using:

```text
Command + R
```

---

## Build Targets

| Target | Product | Bundle Identifier |
|---|---|---|
| Anurja | iPhone and iPad | `com.novotia.anurja` |
| AnurjaWatch | Apple Watch | `com.novotia.anurja.watchkitapp` |
| AnurjaWidget | Widgets and Live Activities | `com.novotia.anurja.widget` |
| AnurjaWatchWidget | Watch Complications | `com.novotia.anurja.watchkitapp.widget` |

### App Group

```text
group.com.novotia.anurja
```

### CloudKit Container

```text
iCloud.com.novotia.anurja
```

---

## Testing

Anurja includes unit testing, model evaluation, UI automation and device-level performance monitoring.

### AnurjaKit

```bash
cd AnurjaKit
swift test
```

Covers:

- Readiness and training load.
- Wearable normalization.
- Storage and synchronization naming.
- Exercise detection.
- Recorded pose fixtures.
- Performance budgets.

### Model Trainer

```bash
cd Tools/AnurjaModelTrainer
swift test
```

Covers:

- Model training.
- Leave-one-person-out evaluation.

### UI Testing

The Anurja scheme includes iPhone and iPad simulator tests covering:

- Onboarding.
- Workout logging.
- Nutrition.
- Data deletion.
- Camera setup.
- Coach sharing.
- Hindi and Tamil application launch.

### Device Performance

Debug builds expose:

- Camera frame rate.
- Thermal state.
- Battery consumption during exercise counting.

---

## Configuration

<details>
<summary><b>Info.plist Permissions</b></summary>

| Key | Purpose |
|---|---|
| `NSCameraUsageDescription` | Camera-based exercise counting and QR scanning |
| `NSHealthShareUsageDescription` | Reading authorized health information |
| `NSHealthUpdateUsageDescription` | Writing authorized health information |
| `NSHomeKitUsageDescription` | HomeKit room conditions and scenes |
| `NFCReaderUsageDescription` | NFC equipment identification |
| `NSBluetoothAlwaysUsageDescription` | Bluetooth heart rate sensors |

Additional configuration:

- `UIBackgroundModes`: `remote-notification`
- `CKSharingSupported`: Coach invitations
- `NSSupportsLiveActivities`: Workout Live Activities
- iPhone orientation: Portrait
- iPad orientation: All orientations
- Localizations: English, Hindi and Tamil

</details>

<details>
<summary><b>Required Signing Capabilities</b></summary>

**iPhone Application**
- App Groups
- HealthKit with background delivery
- iCloud with CloudKit
- Push Notifications
- Sign in with Apple
- HomeKit
- NFC Tag Reading

**Apple Watch Application**
- App Groups
- HealthKit

**Widget and Watch Widget**
- App Groups

</details>

<details>
<summary><b>Debug Configuration</b></summary>

Debug builds support:

```text
-AnurjaInMemoryStore
```

This starts the application with an empty in-memory store without iCloud synchronization. UI tests use this configuration.

</details>

---

## Current Limitations

| Area | Limitation |
|---|---|
| Camera | Camera detection is unavailable in the simulator |
| Auto Detection | Requires a model trained on real exercise recordings |
| Wearables | Watch brand accounts and third-party aggregators are unavailable |
| File Imports | FIT, GPX and TCX imports are unavailable |
| Fitness Equipment | FTMS and power meter decoders are tested but not connected |
| Workouts | Workouts start on iPhone; Apple Watch joins the session |
| Localization | Most strings remain English-only |
| Library Data | Sport, exercise, food names and coaching cues are currently English |

---

## Documentation

Additional project documentation:

| Document | Description |
|---|---|
| [ANURJA_SPEC.md](docs/ANURJA_SPEC.md) | Complete product specification |
| [DECISIONS.md](docs/DECISIONS.md) | Architectural and implementation decisions |
| [APP_STORE_READINESS.md](docs/APP_STORE_READINESS.md) | App Store release checklist |

---

## Development Standards

- Native Swift and SwiftUI implementation.
- Modular and reusable architecture.
- Shared business logic through AnurjaKit.
- On-device exercise processing.
- Data privacy and user consent.
- Automated testing.
- SwiftLint code quality enforcement.

---

<div align="center">

# ANURJA

**Train Smarter. Understand Better. Perform Stronger.**

Built with Swift. Designed for Performance.

<sub>© Anurja · Novotia</sub>

</div>
