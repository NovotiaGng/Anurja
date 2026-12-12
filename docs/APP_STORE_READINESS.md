# App Store readiness

The state of the `anurja-rework` branch at the end of Phase 7. Items marked
**You** need the Apple Developer account, App Store Connect, a lawyer or a
real device; nothing in this repo can do them.

## 1. Accounts, identifiers and capabilities

| Item | State | You |
|:-----|:------|:----|
| Bundle IDs: `com.novotia.anurja` (app), `.widget`, `.watchkitapp`, `.watchkitapp.widget` | Set in the project | Register them; set the team in Signing |
| App group `group.com.novotia.anurja` (all four targets) | In the entitlements | Register it |
| iCloud container `iCloud.com.novotia.anurja`, CloudKit | In the app entitlements | Create it; deploy the schema (record type `Item`, zone `Anurja`) to Production before release |
| Push (`aps-environment`), for CloudKit silent pushes | `development` | Xcode sets `production` when you archive for distribution |
| Sign in with Apple | In the entitlements | Turn on for the App ID |
| HealthKit (app and watch) | In the entitlements. Background delivery was removed: the app doesn't use it | Turn on for both App IDs |
| HomeKit | In the entitlements | Turn on for the App ID |
| NFC tag reading (`TAG`) | In the entitlements | Turn on for the App ID |

## 2. Purpose strings (Info.plist)

All of these are present and match what the code does:

- Camera, for rep counting and QR scanning. Video is processed on the device and never saved. The wording was corrected in Phase 7: it used to say clips could be saved "if you agree", but clip saving was removed in Phase 6.
- HealthKit read and write, on the iPhone and the watch.
- HomeKit.
- Bluetooth, for heart rate straps.
- NFC.

## 3. Privacy manifests (`PrivacyInfo.xcprivacy`)

| Target | Required-reason APIs declared |
|:-------|:------------------------------|
| Anurja | UserDefaults `CA92.1` (app only) and `1C8F.1` (app group); system boot time `35F9.1` (camera frame timestamps) |
| AnurjaWatch | UserDefaults `1C8F.1`; system boot time `35F9.1` (motion timestamps) |
| AnurjaWidget, AnurjaWatchWidget | UserDefaults `1C8F.1` |

- Tracking: none. Tracking domains: none.
- Collected data types: none (see section 4).
- MediaPipe 0.10.35 ships no privacy manifest of its own. It makes no network calls when it runs on the device. **You:** check that Xcode's privacy report on the archive lists no surprises.

## 4. Privacy nutrition label (App Store Connect answers)

**Proposed answer: "Data Not Collected".** Here's why:

- Anurja has no server, no analytics, no advertising and no crash-reporting SDK.
- Health, fitness, workout, nutrition and profile data stays on the device. If the user turns syncing on, it goes to their own private iCloud database through CloudKit, which the developer can't read.
- Coach sharing uses CloudKit sharing from the athlete's iCloud to the coach's. It's still not sent to the developer.
- Camera frames are processed on the device and thrown away. Data collection mode saves landmark files on the device, and those leave it only when the user exports them with the share sheet.

Apple's definition: data counts as "collected" only when it's sent off the device in a way the developer or a third-party partner can access. **You:** confirm this reading with your lawyer. If you later add analytics, crash reporting or a server, the label must change.

## 5. App Review notes (paste into "Notes for review")

> **HealthKit.** Anurja reads workouts, heart rate, heart rate variability, resting heart rate, sleep and activity to show training load and a daily readiness score with its reasons. It writes the workouts, meals and water the user logs. Health data is never used for advertising and never leaves the device except to the user's own iCloud if they turn syncing on.
>
> **HomeKit.** Optional, under More › Home view. Anurja reads temperature, humidity, CO₂, air quality and light level in the room the user picks, and runs a scene only when the user taps it. Scenes that include locks, garage doors, doors, windows, security systems or cameras are not offered.
>
> **Camera.** Used to count reps (on-device pose estimation with Google's MediaPipe) and to scan equipment QR codes. No video or photo is saved or uploaded. The simulator has no camera, so please review camera counting on a device: Train › Camera rep counting › Bodyweight squat › Start counting, with the whole body in view about 3 m away.
>
> **Sign in with Apple** is only needed for iCloud sync and coach sharing. Everything else works without an account.
>
> **Apple Watch.** The watch app shows workouts started on the iPhone and streams heart rate and motion during a session.
>
> Anurja gives general fitness guidance and is not a medical device.

**You:** give App Review a demo iCloud account with sample data, or say that no login is needed for the core features.

## 6. Third-party code and model licences

| Component | Licence | Where it's credited |
|:----------|:--------|:--------------------|
| MediaPipeTasksVision and MediaPipeTasksCommon 0.10.35 (Google) | Apache 2.0 | More › Acknowledgements, with the full licence text (`ThirdPartyNotices.txt`) |
| Pose Landmarker lite model (`pose_landmarker_lite.task`, SHA-256 `59929e1d…0d574a`) | Apache 2.0 (Google's model card) | Same screen |

No other third-party code ships in the app. The trainer is a separate macOS tool and isn't shipped.

## 7. Supportive-not-medical wording

In place:

- Onboarding: the health questionnaire, and a disclaimer before the plan (`DisclaimerText`).
- The weekly goals and the nutrition targets are labelled "general guidance, not a medical prescription".
- Readiness always shows its reasons, is labelled as guidance, and a coach can override it.
- Camera form cues say "Guidance from the camera, which can be wrong. It is not a medical judgement."
- Camera counts show a confidence level, ask for a check when it is low, and the reps and load can always be edited before saving.

**You:** get a legal review of whether any feature could count as a medical device (spec 13). This matters most for the readiness score and the health questionnaire's advice to see a doctor.

## 8. Minors

Users under 18 are detected from their date of birth. Coach sharing needs a parent or guardian's consent first. Data collection mode is for adults only. **You:** pick the age rating in App Store Connect; Health and Fitness with no objectionable content is usually 4+. Check DPDP Act parental-consent requirements with your lawyer.

## 9. Before you submit (needs a device or an account)

- [ ] Do a set of squats on a real iPhone: check the camera rotation, the rep count, the frame rate and thermal readout (debug builds), and battery use over a 20-minute session.
- [ ] Pair an Apple Watch: check heart rate and motion streaming and the clock alignment.
- [ ] Do two iCloud accounts and a coach share end to end. The UI tests stop at Sign in with Apple.
- [ ] Use a HomeKit home with a sensor and a scene.
- [ ] Write and read an NFC tag.
- [ ] Deploy the CloudKit schema to Production.
- [ ] Add screenshots for 6.9" iPhone, 13" iPad and Apple Watch.
- [ ] Fill in the privacy policy URL and support URL in App Store Connect. The privacy policy must describe HealthKit use.
- [ ] Auto mode (naming the exercise) stays hidden until a model trained on real, consented recordings is bundled. Don't ship the synthetic model.
