# Anurja: Product and Integration Specification


## 1. The Problem

Most gym training is driven by inspiration: what someone saw, half-remembers, or assumes they should do. Everyday gym-goers who simply want to stay healthy often follow random routines, stall, get injured or quit. For athletes preparing for zonal, state or national competition the problem is more serious, because the training, the food, the sleep and the body's response to all of it are never connected.

- Training is not logged against a plan, so load and progression are guesswork.
- Food and hydration are rarely recorded, so energy and recovery cannot be explained.
- Daily activity is invisible.
- Beginners and regular gym-goers have no guidance on what to do, how to progress or when to rest, and no way to see whether they are actually getting healthier.
- Heart rate, blood pressure and glucose are checked occasionally, as isolated readings, and their trends are never accounted for.
- Coaches see athletes for a few hours a day and have no view of the other twenty.
- The environment where athletes sleep, recover and train (room temperature, air quality, lighting) is never considered, even though it directly affects performance.

## 2. The Vision

**Anurja** (from the Sanskrit root for energy) is a daily training and health monitoring system for competitive athletes and for everyday people who go to the gym to stay healthy, built around one question:

> Given what this person did, ate, and how their body and environment responded, what should training look like tomorrow?

Anurja logs training, nutrition and activity, tracks vitals as trends rather than snapshots, reads the home and gym environment, and turns all of it into a daily readiness picture for the athlete, the everyday gym-goer, and their coach or trainer. Competitive athletes get the full performance view. Everyday users get a simpler, goal-based view of the same engine.

## 3. Who It Is For

| User | Need |
|:-----|:-----|
| **Athlete** (zonal, state, national level) | A simple daily routine: log, check readiness, follow the plan |
| **Everyday gym-goer** (beginner to experienced) | A clear plan, simple logging, visible progress and safe guidance to build and keep a healthy habit |
| **Coach or personal trainer** | One view of every athlete's or client's load, recovery and vitals trends |
| **Academy or gym owner** | A connected facility where training spaces support the session automatically, and members who stay engaged |
| **Support staff** (physio, nutritionist) | Shared data to adjust recovery and diet |

## 4. The Three Domains

Anurja is one product experienced through three surfaces. Each has a distinct role.

### 4.1 iPhone: The Athlete's Daily Companion

The iPhone is where the athlete lives day to day and the primary hub for health data.

- **Morning check-in:** readiness score, sleep summary, resting heart rate, HRV, and today's session.
- **Workout logging:** sets, reps, load, RPE and notes per session, with sport-specific templates.
- **Nutrition logging:** meals, calories, macros and hydration, with barcode scan, saved meals and a food database that covers Indian foods properly.
- **Vitals trends:** heart rate, blood pressure and glucose over days and weeks, compared against the athlete's own baseline.
- **Environment card:** bedroom and gym conditions pulled from the Home integration.
- **Alerts:** notifications when a metric drifts from baseline.
- **Apple Watch companion:** live heart rate during sessions, quick set logging, haptic rest timers.

### 4.2 iPad: The Coach's Command Center

The larger screen is designed for analysis and planning.

- **Squad overview:** a split-view layout with the athlete list on the left and detail on the right, with status flags (green, amber, red) for readiness.
- **Athlete deep-dive:** weekly load charts, sleep and HRV trends, nutrition adherence, vitals history.
- **Compare mode:** two or more athletes side by side, or an athlete against their own previous training block.
- **Plan builder:** drag-and-drop periodised plans, with Apple Pencil annotation for notes and technique cues.
- **Squad review mode:** a presentation-friendly layout for team meetings at the academy.
- **Gym control panel:** a coach can run gym scenes and see live room conditions (see 4.3).

If an athlete uses an iPad alone, the athlete experience works there too, since HealthKit is available on iPadOS 17 and later.

### 4.3 Home View: The Connected Home and Gym

This is what makes Anurja different from a standard fitness tracker. "Home view" means integration with Apple's Home ecosystem (HomeKit and Matter accessories), deployed in **two places: the athlete's home and the gym.** The app can read the physical environment and control it, so the space supports the training and recovery plan instead of ignoring it.

#### At Home: The Recovery Environment

The athlete's home, especially the bedroom, is where recovery happens. Anurja links the environment to the sleep and readiness data.

- **Sleep room monitoring:** temperature, humidity, air quality or CO2, and light level from compatible sensors. Anurja correlates these with sleep duration, HRV and resting heart rate, so an athlete can see, for example, that sleep quality drops when the room is above a certain temperature.
- **Wind-down scene:** a "Recovery Night" scene that dims lights, sets the AC or fan to the athlete's preferred sleep temperature, and silences non-essential devices at a time set by the plan.
- **Wake-up scene:** gradual light-up and a morning readiness summary on a smart display or HomePod, scaled to the day's session intensity.
- **Hydration and meal prompts:** reminders delivered through home speakers at the times set by the nutrition plan.
- **Post-session recovery scene:** on arriving home after a hard session, lights and climate shift to a recovery setting and a reminder for the recovery meal and fluids appears.
- **Automations by readiness:** if readiness is red, the next morning's alarm can be pushed later, subject to the athlete's approval.

#### In the Gym: The Training Environment

The gym owner or academy sets up a Home for the facility and invites coaches and athletes as members, so the app can control and read gym accessories.

- **Session scenes:** "Strength Session," "Conditioning," "Mobility and Cooldown." Each scene sets lighting, fan or AC level and, if desired, music or announcements through connected speakers.
- **Live conditions:** temperature, humidity and air quality in the training area. Heat and humidity are recorded against each session as context for heart rate and perceived exertion, so a hard-feeling session in a hot room is interpreted correctly.
- **Heat-stress alerts:** if conditions cross configured limits during a session, the coach receives an alert and a scene can start extra ventilation.
- **Presence-based start:** an NFC tag or a motion or occupancy sensor at a station or room entrance can start a session, begin a Live Activity on the athlete's phone and load the day's plan.
- **Attendance:** check-in at the gym door through an NFC tag or accessory event, logged automatically for the coach.
- **Warm-up and cool-down timers:** shared room timers and cues through smart speakers or displays.
- **Equipment data:** connected cardio machines, strength equipment, sensors and the exercise library that covers every machine in the gym are described in Section 8.

#### What Home View Is and Is Not

- It **reads and controls compatible smart accessories** through Apple's Home framework: lights, thermostats or smart AC controllers, fans on smart plugs, speakers, sensors, locks.
- It **does not turn dumb gym equipment into smart equipment.** Equipment integration depends on GymKit or Bluetooth support.
- It needs a **home hub** (HomePod, Apple TV or similar) for automations and remote access, both at home and in the gym.
- It is **optional.** The app is fully usable without any smart-home hardware.

## 5. Preloaded Sport Library

Anurja ships with the sports in which SRM students have won medals already loaded, so an athlete or coach picks a sport and gets a sensible starting setup without configuring anything. Each sport profile can be edited by the coach, and new sports can be added.

### 5.1 What Each Sport Profile Contains

- **Events and disciplines:** for example 100 m, 400 m, 1500 m, relays, long jump, triple jump, javelin and shot put under athletics.
- **Session types:** technique, strength, conditioning, skill drills, match or competition, recovery.
- **Metrics to log:** the measures that matter for that sport (see the table below), so the logging screen shows only what is relevant.
- **Exercise templates:** starter exercises linked to the equipment library in Section 8.
- **Workload rules:** how training load is counted for that sport, for example throws for javelin and shot put, balls bowled for cricket, rounds for kickboxing.
- **Readiness adjustments:** sport-specific warnings, such as shoulder and elbow workload for throwers and bowlers, or weight trend checks for weight-class sports.
- **Health app mapping:** the closest Apple Health workout type, so the session appears correctly in Apple Health and on Apple Watch.
- **Season calendar template:** base, build, pre-competition, competition and recovery phases, with space for zonal, state and national dates.

The library is bundled with the app, so it works offline from the first launch, and updates are delivered from the backend. Reference standards such as qualifying marks should only be added from official federation records and checked before use.

### 5.2 Starter Sport Profiles

| Sport and events | Metrics logged | Preloaded training content |
|:-----------------|:---------------|:---------------------------|
| **Athletics: sprints** (100 m, 400 m, relays) | Time, split times, distance, repetitions, rest, heart rate | Starts and accelerations, flying runs, hill sprints, plyometrics, baton exchanges, squats and Olympic-style lifts |
| **Athletics: middle distance** (1500 m) | Distance, pace, lap splits, heart rate zones, weekly distance | Intervals, tempo runs, long runs, strides, strength and mobility |
| **Athletics: jumps** (long jump, triple jump) | Attempts, distance, run-up length, take-off notes | Approach runs, bounds, box and depth jumps, sprint work, leg strength |
| **Athletics: throws** (javelin, shot put) | Throw count, distance, implement weight, arm workload | Technique throws, medicine ball throws, lifts, rotational core work, shoulder care |
| **Archery** | Arrows shot, score per end, distance, group size, heart rate | Shooting sessions, bow strength, shoulder and core stability, breathing and focus drills |
| **Badminton** | Duration, games and scores, heart rate, jump count | Footwork patterns, multi-shuttle drills, plyometrics, shoulder care, match play |
| **Basketball** | Minutes, scores, heart rate, sprints, jumps, shooting results | Shooting drills, agility, plyometrics, strength, game play |
| **Chess** | Games, hours of play and study, rating, sleep and stress trends | Study blocks, timed games, aerobic fitness, focus and recovery routines |
| **Cricket** | Balls bowled, batting minutes, sprints, throws, heart rate | Nets, fielding drills, throwing programme, bowling load management, strength |
| **Cycling** (road, time trial) | Distance, speed, power, cadence, heart rate, elevation | Endurance rides, intervals, time trials, leg strength and core work |
| **Diving** | Dives, dive type and difficulty, scores, board or platform height | Dry-land and trampoline work, flexibility, core, plyometrics, pool sessions |
| **Equestrian** | Ride time, discipline, penalties or scores, heart rate | Riding sessions, balance, core strength, flexibility, fitness conditioning |
| **Football** | Match minutes, distance, sprints, heart rate | Small-sided games, speed and agility, endurance, strength |
| **Karate** | Rounds, duration, drills, sparring, body weight, heart rate | Kata and kumite practice, speed and power drills, conditioning, flexibility |
| **Kickboxing** | Rounds, round length, heart rate, sparring, body weight | Bag and pad work, footwork, sparring rounds, conditioning |
| **Powerlifting** | Sets, reps, load, RPE, estimated one-rep max, body weight | Squat, bench press and deadlift programmes, accessory work, peaking blocks |
| **Rope skipping** | Duration, jump count, jumps per minute, heart rate | Speed and endurance sets, double-unders, footwork variations |
| **Silambam** | Duration, forms practised, bout rounds, heart rate | Staff and footwork drills, forms, bouts, flexibility and endurance |
| **Swimming** | Distance, laps, stroke, pace per 100 m, stroke rate, heart rate | Set-based pool sessions, drills, intervals, dry-land strength |
| **Volleyball** | Match minutes, sets, jump count, heart rate | Jump training, spiking and serving drills, shoulder care, game play |
| **Yoga** | Duration, style, sequence, breathing rate, heart rate variability | Flows and sequences, breathing practice, mobility and recovery sessions |

### 5.3 Sport-Specific Care Rules

- **Throwing and striking load:** javelin, shot put, cricket bowling and similar sports count throws or balls as a workload, and warn when the weekly total rises too quickly.
- **Weight-class sports** (karate, kickboxing, powerlifting): the app tracks body weight trends and hydration, and flags rapid weight changes so athletes and coaches can step in. It never recommends dehydration or crash weight cuts.
- **Skill and focus sports** (chess, archery, equestrian): sleep, stress, resting heart rate and heart rate variability carry more weight in the readiness picture than physical load.
- **Multi-event athletes:** an athlete can hold a primary sport and secondary sports, and total load is combined across all of them.

## 6. Training Types and Programs

Anurja is not limited to sport. It includes a library of training types, so athletes and everyday users can train for a goal such as power, strength or stamina, whatever their sport or level. Sport profiles (Section 5) and training types work together: a sprinter's week might combine power, speed and strength sessions.

### 6.1 Training Type Library

| Training type | Purpose | How it is logged | Key metrics |
|:------------------|:--------------------------|:----------------------|:--------------------------|
| **Power training** | Move force quickly: jumping, throwing, sprinting and explosive lifting | Sets, reps and load, with attempts or jumps | Load, reps, bar speed or jump height and power where sensors exist, rest time |
| **Strength training** | Lift heavier loads and get stronger | Sets, reps, load, RPE | Volume, estimated one-rep max, personal bests |
| **Hypertrophy (muscle building)** | Increase muscle size | Sets, reps, load, RPE | Weekly sets per muscle group, volume, progression |
| **Muscular endurance** | Sustain effort over many repetitions | Sets, reps, time under load | Reps to fatigue, time, load |
| **Aerobic endurance** | Build stamina and heart health | Distance and pace, or timed session | Duration, distance, heart rate zones, pace |
| **High-intensity interval training (HIIT)** | Improve fitness in short, hard efforts | Intervals and rounds | Work and rest times, rounds, heart rate peaks and recovery |
| **Speed and agility** | Faster acceleration and change of direction | Distance and pace, attempts | Times, splits, repetitions |
| **Plyometrics** | Jumping and bounding for elastic power | Sets, reps, attempts | Jump count, jump height, contacts per session |
| **Functional and circuit training** | Whole-body fitness with varied movements | Intervals and rounds, or circuits | Rounds, time, reps, heart rate |
| **Calisthenics and bodyweight** | Strength using bodyweight | Sets and reps | Reps, hold times, progression level |
| **Mobility and flexibility** | Range of motion and joint health | Timed session | Duration, routine, range of motion notes |
| **Core and stability** | Trunk strength and balance | Sets, reps, holds | Hold times, reps, progression |
| **Mind-body** (yoga, breathing) | Recovery, balance and stress control | Timed session | Duration, breathing rate, heart rate variability |
| **Fat-loss programs** | Reduce body fat in a sustainable way | A mix of strength, cardio and daily activity | Weekly activity minutes, steps, body measurements, trends |
| **Return to training** | Rebuild gradually after a break or injury, ideally with a physiotherapist | Graded sessions set by a professional | Pain and comfort ratings, load progression |
| **Older adult fitness** | Strength, balance and everyday function | Sets, reps and balance exercises | Reps, balance holds, walking tests, steps |

### 6.2 Power Training in More Detail

Power is how quickly force is produced, so power training uses moves that are fast and explosive, performed with good technique and full recovery between sets. It matters for sprinters, jumpers, throwers and many team sports, and it is also valuable for everyday users, including older adults, for staying strong and quick in daily life.

- **Typical exercises:** jump squats, box jumps, medicine ball throws, kettlebell swings, sled pushes and sprints, weightlifting variations (for example cleans and snatches and their simpler versions), and plyometric bounds.
- **How it is programmed:** low repetitions per set, moderate loads moved with maximum intent, and longer rest between sets than in strength or endurance work. Coaches can edit all of these.
- **What is tracked:** load, reps, rest and, where sensors are available, bar speed, jump height or power output. Without sensors, the app records load, reps and an effort or "speed felt" rating.
- **Safety:** technique comes first, so the app starts beginners on simpler versions, increases difficulty gradually, and limits how fast the amount of explosive work can rise from week to week.

### 6.3 Programs and Templates

- **Ready-made programs** for each training type and level: for example a beginner full-body plan, an upper-lower split, a push-pull-legs split, a 12-week powerlifting block, a power and speed block for sprinters and jumpers, and a home or minimal-equipment plan.
- **Progression rules built in:** for example, add load when all target reps are completed, with planned lighter weeks every few weeks to recover.
- **Custom programs:** coaches, trainers and experienced users can build their own from the exercise and equipment library (Section 8) and share them.
- **Periodisation:** block structures for athletes, with phases that follow the season calendar.

## 7. Everyday Fitness Mode

Many Anurja users will not be competitive athletes. They go to the gym to stay healthy, lose weight, build strength or simply feel better. Everyday Fitness Mode gives them the same powerful engine with a simpler, goal-based experience. A user can switch to Athlete Mode at any time by choosing a sport.

### 7.1 Getting Started

At first launch the app asks a few short questions:

- **Goal:** get fitter, lose fat, build muscle, get stronger, improve stamina, move better, or stay healthy.
- **Experience:** new to exercise, returning after a break, or regular gym-goer.
- **Schedule:** days per week and minutes per session.
- **Where and with what:** full gym, home, or minimal equipment.
- **Health and limitations:** a short pre-exercise health questionnaire, injuries, and conditions such as high blood pressure, diabetes, heart conditions or pregnancy. Where answers suggest caution, the app advises speaking to a doctor before starting and uses gentler progressions.

From the answers, the app builds a starter plan from the program library (Section 6) and adjusts it as the person trains.

### 7.2 The Everyday Experience

- **Today screen:** today's workout, a simple readiness message in plain language (for example "good to go," "normal day," or "take it easier"), and the day's activity and hydration progress.
- **Weekly goals:** active minutes and strength sessions, shown against the commonly recommended targets for adults of about 150 to 300 minutes of moderate activity and at least two muscle-strengthening days each week.
- **Easy workout logging:** the same workout flow as in Section 10, with templates, last-session values pre-filled, and an Apple Watch app. Gym equipment is identified with QR or NFC tags (Section 8).
- **Progress:** weight, measurements, strength gains, personal bests, consistency streaks and trend charts, with optional private progress photos.
- **Nutrition:** simple meal and water logging, with calorie and protein ranges based on the person's goal and a food database that covers Indian foods.
- **Habits and motivation:** reminders, streaks, weekly summaries, friendly challenges and milestones, with notifications the user can tune or turn off.
- **Insights in plain language:** for example "your resting heart rate has dropped over the last month" or "you slept less on days before your weakest sessions," instead of raw numbers.
- **Health trends:** heart rate, blood pressure and glucose are shown as trends. People who monitor these because of a health condition use ranges set by their doctor.

### 7.3 Personal Trainers and Gyms

- **Personal trainers** manage clients with the same tools coaches use: assign programs, see progress, adjust loads and message clients.
- **Gyms** can offer Anurja to members with check-in, equipment QR and NFC tags, and the Home view scenes in Section 4.3, and can see anonymous equipment utilisation to plan their floor.
- **Group classes** such as HIIT, yoga and circuits log through the same timed and interval modes.

### 7.4 Safety and Responsible Design for General Users

- **Supportive, not medical:** the app gives training and wellness guidance and does not diagnose or treat. In-app wording and the pre-exercise questionnaire reflect this, and legal advice should confirm the final wording.
- **Conservative alerts:** unusual readings (for example repeated high blood pressure, very high resting heart rate or low glucose) lead to a message to rest and speak to a doctor, and urgent symptoms such as chest pain direct the user to emergency help. The app does not set its own medical limits. It uses the user's doctor-set ranges or clearly labelled general guidance.
- **Gradual progression:** weekly increases in load and explosive work are capped, and beginners start with simpler exercises.
- **Healthy nutrition guardrails:** no extreme calorie targets, no encouragement of crash dieting, and extra care with users who show signs of disordered eating.
- **Minors, pregnancy and older adults:** age and condition-appropriate defaults, parental consent for minors, and clear advice to consult a professional where needed.
- **Privacy:** the same consent controls as for athletes. Nothing is shared with a trainer, gym or friend unless the user chooses to share it.

## 8. Gym Equipment and Exercise Integration

Anurja covers **all gym equipment**, whether or not a machine is smart. It does this with three layers: a library that knows every piece of equipment and the exercises it supports, a set of connections that pull data automatically from machines that can send it, and fallback logging for everything else.

### 8.1 Layer 1: Equipment and Exercise Library (covers every machine)

Every piece of equipment in the gym is registered in the app, and each one is linked to the exercises that can be done on it.

- **Equipment catalog:** free weights (barbells, dumbbells, kettlebells, plates), racks and benches, cable stations, selectorised machines (leg press, chest press, lat pulldown, leg curl and so on), plate-loaded machines, cardio machines (treadmill, bike, rower, ski erg, cross-trainer, stair climber), and functional gear (battle ropes, sleds, plyo boxes, resistance bands, medicine balls, TRX).
- **Exercise library:** each exercise records its equipment, primary and secondary muscles, movement pattern (push, pull, hinge, squat, carry, rotate), sport relevance, setup and technique cues, default metrics (sets, reps, load, time, distance, power) and common variations.
- **Equipment-to-exercise mapping:** tapping a machine shows every exercise possible on it. Choosing an exercise shows which equipment can do it.
- **Substitutions:** if the equipment is busy, broken or missing, the app suggests an equivalent exercise on other equipment that trains the same movement pattern.
- **Sport-specific programming:** coaches build sessions from this library, for example Olympic lifts on a platform for a weightlifter, sled work for a sprinter, rowing and ski erg for a swimmer's dryland.
- **Prescriptions:** each exercise in a plan can carry sets, reps, load, tempo, rest, and a target (RPE, heart rate zone, bar speed, power or pace).
- **Custom equipment:** gym owners can add any machine, brand or custom rig and attach exercises to it.

**Identifying equipment quickly.** The gym owner prints QR codes or NFC tags from the app and fixes one to each machine or station. An athlete taps or scans a tag to open that machine, see today's prescribed exercise on it, and log the set in seconds. The same tag can mark the athlete's presence at that station.

### 8.2 Layer 2: Connected Equipment (automatic data)

Where equipment can transmit data, Anurja connects to it so the athlete does not have to type anything.

| Equipment | How it connects | Data captured |
|:----------|:----------------|:--------------|
| Compatible cardio machines (treadmill, bike, elliptical, rower, stair climber) | Apple GymKit pairing with Apple Watch, or the standard Bluetooth Fitness Machine Service (FTMS) | Pace, speed, incline, distance, power, cadence, strokes, time, calories |
| Concept2 rowers, SkiErg, BikeErg | Bluetooth from the performance monitor | Pace, power, stroke rate, distance, splits |
| Bikes with power meters, speed and cadence sensors | Bluetooth sensors | Power, cadence, speed |
| Smart strength machines and connected cable systems | Vendor cloud APIs or partnership integrations, where the manufacturer offers them | Reps, load, range of motion, tempo, power |
| Bar-speed (velocity) sensors and smart barbells | Bluetooth, or the vendor's API | Bar velocity, power, rep count, range of motion |
| Chest straps and arm-band heart rate sensors | Bluetooth heart rate profile | Live heart rate and heart rate variability |

Which machines can be connected depends on the model and manufacturer. Each connection is verified in the pilot gym before it is promised to customers, and an unsupported machine simply falls back to Layers 1 and 3.

### 8.3 Layer 3: Logging Where No Data Is Available

Many machines and nearly all free weights send nothing, so Anurja makes manual and assisted logging fast.

- **Quick-entry set logger:** load and reps pre-filled from the plan and the previous session, adjusted with a tap or the Digital Crown.
- **Apple Watch assistance:** the watch shows the current exercise and set, starts rest timers, and can estimate repetitions from motion sensors. Rep counts from motion are estimates and are always editable.
- **Voice logging:** Siri and App Intents, for example "Log 5 reps at 80 kilograms."
- **Copy last session:** one tap repeats the previous workout.
- **Camera and watch detection:** reps and form can be detected automatically from the iPhone or iPad camera together with the watch data, as described in 8.6.

### 8.4 The Live Session Experience

1. The athlete arrives, and an NFC check-in or a gym scene starts the session.
2. The Watch and the iPhone Live Activity show the first exercise, its equipment and the target.
3. At each station, the athlete scans the tag. Connected machines stream data automatically. Other sets are logged with a tap.
4. Heart rate, heat and humidity (from the gym's Home sensors) and session load are recorded in real time.
5. The coach sees live progress for the whole squad on the iPad.
6. At the end, the session is summarised and fed into the readiness score for the next day.

### 8.5 Insights for the Coach and the Gym Owner

- Load per muscle group, movement pattern and equipment over time.
- Personal records and progression for each exercise.
- Planned versus completed work, with substitutions shown.
- **Equipment utilisation:** which machines are busy at which hours, helping the owner with layout, queue management, purchasing and maintenance schedules.
- Maintenance flags based on usage hours, where equipment data is available.

### 8.6 Exercise Detection: Camera and Watch

Anurja can recognise the exercise being done, count repetitions and check form by combining what the camera sees with what the watch feels. This works for free weights and machines alike, so it also helps with the equipment that sends no data.

**How it works**

1. **Camera:** the iPhone or iPad is placed on a stand or tripod, or a gym-mounted device, with the athlete's full body in view. MediaPipe Pose Landmarker runs on the device in live-stream mode and returns 33 body landmarks per frame, in image coordinates and in 3D world coordinates.
2. **Watch:** the Apple Watch (or another supported watch) streams motion data (accelerometer and gyroscope), heart rate and wrist movement during the set.
3. **Time alignment:** both streams carry timestamps and are aligned at the start of each set, so a frame and a wrist movement can be matched.
4. **Features:** the app turns landmarks into joint angles, range of motion, movement speed, tempo, left-right symmetry and trunk position, and turns watch data into motion windows.
5. **Recognition:** a classifier trained for Anurja reads the combined features and identifies the exercise. A repetition counter finds each rep from the repeating pattern of joint angles, confirmed by the watch motion.
6. **Results:** the set appears in the log with exercise, reps, tempo, range of motion and a confidence level. The athlete confirms or corrects it with a tap.

**Modes**

- **Auto mode:** the app detects the exercise and counts reps without any input.
- **Assisted mode:** the athlete picks the exercise (or scans the equipment tag), and the app counts reps and checks form. This is more accurate than auto mode.
- **Watch-only and manual modes:** used when no camera is available or the view is blocked.

**What it measures**

- Rep count, set duration and tempo (time lowering and lifting).
- Range of motion and depth, for example squat depth or elbow bend.
- Symmetry between left and right sides.
- Form cues such as trunk lean or knee alignment, shown as guidance for the athlete and coach and never as a medical judgement.
- For jumps, throws and sprints: attempt counting and simple movement metrics where the view allows it. Barbell position is not tracked directly, so bar speed still needs a sensor.

**Setup guidance in the app**

- Short instructions for camera placement and angle for each exercise (for example a side view for squats and deadlifts), distance, lighting and keeping the full body in frame.
- A quick check before the set that shows whether the body is fully detected.

**Privacy and safety**

- Video is processed on the device and is not saved or uploaded by default. Only the recorded results are kept. Saving clips for coach review is optional, stored on the device first, and needs the athlete's consent.
- In a shared gym the athlete selects who to track, and no one else's data is stored.
- Extra care for minors, including parental consent for any saved video.
- The camera is used only while a detection set is active, and a clear indicator is shown.

**Limits to be honest about**

- Accuracy drops with poor lighting, loose clothing, equipment blocking the body, crowded backgrounds or the athlete being partly out of frame.
- Detection is an estimate, so every result can be edited.
- Camera processing uses battery and heat, so long sessions use a lower frame rate and the app can pause detection between sets.
- The exercise recogniser is only as good as the examples it was trained on, so it starts with a small set of common exercises and grows as more labelled, consented recordings are collected.

**Models**

- **Pose model:** the pre-trained MediaPipe Pose Landmarker model from Google, bundled with the app. Its licence is checked and its attribution included.
- **Anurja's own model:** trained with Apple's Create ML on landmark and watch features and exported as a Core ML model file, then versioned and tested. See the build prompt for the training pipeline.

## 9. Wearable Integration: Apple Watch and Other Watches

Athletes use many kinds of wearables, so Anurja treats the wearable as a data source, not as a single device. Apple Watch gets the deepest integration, and other brands are supported through several routes.

### 9.1 Apple Watch (native)

A native watchOS app works with the iPhone app and with HealthKit.

- **Live workout session:** continuous heart rate, active energy and motion data during training through a workout session on the watch.
- **At the station:** current exercise, set counter, rest timer with haptics, quick logging, and GymKit pairing for compatible cardio machines.
- **Health data read through HealthKit:** heart rate, resting heart rate, heart rate variability, sleep and sleep stages, respiratory rate, VO2 max estimates, wrist temperature, and blood oxygen where the model and region support them, plus workouts and activity.
- **Glanceable:** complications and widgets show readiness and the next session.
- **Reliable sync:** data syncs in the background to the iPhone, then to the coach if the athlete has consented.

### 9.2 Other Watches and Wearables

No single method covers every brand, so Anurja uses a prioritised set of routes.

| Route | How it works | Typical coverage |
|:------|:-------------|:-----------------|
| **1. HealthKit** | The brand's own app writes data to Apple Health, and Anurja reads it | Many brands, though the data types written vary (workouts, heart rate and steps are common, sleep and HRV less so) |
| **2. Vendor cloud APIs** | The athlete signs in to their brand account and approves access, and Anurja pulls data from the vendor | Brands with developer programs, such as Garmin, Polar, Fitbit, Whoop, Oura, Withings, Suunto and Coros. Some require partner approval. |
| **3. Aggregator service** | One integration through a third-party service that connects many brands | Fastest way to cover many brands, with added cost and one more party handling health data |
| **4. Live Bluetooth heart rate broadcast** | The watch or strap broadcasts heart rate over the standard Bluetooth profile and the app listens | Many sports watches and all chest straps, giving live heart rate during sessions without any cloud |
| **5. File import** | The athlete or coach imports FIT, GPX or TCX workout files | Fallback for any device that exports workouts |

Notes on specific limits:

- Some Android-first watches (for example Samsung Galaxy Watch) have limited or no support for iPhone, so their data may not be accessible. Support for each brand is verified before it is listed in the app.
- Vendor API terms, approvals and availability change over time, so each integration is checked against the current vendor documentation before it is built.

### 9.3 Making Data from Many Devices Comparable

Different devices measure the same thing in different ways, so Anurja normalises everything.

- **One internal data model:** every source is converted to the same structure (heart rate, HRV, sleep, workouts, steps, temperature), tagged with the device that produced it.
- **Source priority rules:** for example, a chest strap beats a wrist sensor for heart rate during a session, and the athlete's main watch is used for overnight sleep and HRV.
- **De-duplication:** if two devices record the same workout or night of sleep, only one is kept, with the other retained as a reference.
- **Per-device baselines:** HRV methods and sleep algorithms differ between brands, so each athlete's baseline is built from one device at a time. If the athlete changes watch, the app starts a new baseline instead of mixing the two.
- **Raw data over brand scores:** vendor readiness, recovery and strain scores are proprietary and not comparable. Anurja can show them for reference but calculates its own readiness score from raw signals.
- **Data quality flags:** gaps, poor wear time, motion artefacts and low-confidence readings are flagged and down-weighted.
- **Time handling:** all data is stored with time zone information so travel to competitions does not distort daily summaries.

### 9.4 Athlete Control

- A "Connected devices" screen lets the athlete connect or disconnect each source and choose which one is primary.
- Each data type from each source can be turned on or off, and shared or not shared with the coach.
- Disconnecting a source stops new data and, on request, deletes data already imported from it.

## 10. Workout Logging and Data Transmission

Logging works like the workout flow in popular fitness apps: start a workout, see live numbers, finish, review a summary, and have everything saved and synced automatically. The same flow runs on the Apple Watch and the iPhone.

### 10.1 The Workout Flow

1. **Start:** choose the planned session for today, or pick a sport and session type. A gym scene or an NFC tap can start it automatically.
2. **Record:** a live screen shows the metrics for that sport, with large buttons for lap, set, round or attempt, plus pause and resume.
3. **Finish:** the athlete ends the workout and adds a session effort rating (RPE from 1 to 10) and a short note.
4. **Summary:** the app shows duration, heart rate zones, distance or reps, personal bests, and planned versus completed work.
5. **Save and sync:** the session is stored on the device, sent to Apple Health and the Anurja backend, and the coach is updated.

### 10.2 Logging Modes

Each sport uses one or more modes, so the screen always fits the activity.

| Mode | Used for | What the athlete records |
|:-----|:---------|:-------------------------|
| **Distance and pace** | Sprints, 1500 m, cycling, football conditioning | Time, distance, pace or speed, laps and splits, route if outdoors |
| **Intervals and rounds** | Sprint repetitions, kickboxing, karate, rope skipping, silambam | Work and rest timers, number of rounds or repetitions, heart rate per interval |
| **Sets, reps and load** | Powerlifting, gym strength, throws training | Exercise, sets, reps, load, RPE, rest |
| **Attempts** | Long jump, triple jump, javelin, shot put, diving, archery | A list of attempts with the result of each (distance, score, points) |
| **Pool laps** | Swimming | Pool length, laps, stroke, pace per 100 m, rest |
| **Match or game** | Badminton, basketball, cricket, football, volleyball | Minutes played, score, simple match stats, heart rate |
| **Timed session** | Chess, yoga, equestrian | Duration, style or discipline, scores or notes, heart rate and breathing where available |

### 10.3 What Every Workout Record Contains

- Sport or training type, event and session type, plus whether it was planned or unplanned.
- Start and end time, duration, and time zone.
- Heart rate series and zones, active energy, distance and other sensor data from the Watch, other watches or connected equipment.
- Session effort rating, and **session load** (duration multiplied by effort rating) so every sport can be compared on one scale. Heart-rate-based load is added where available.
- Equipment used (from the equipment library), location and, where the Home integration is active, room temperature and humidity.
- How each set was recorded (camera and watch detection, watch only, connected equipment or manual) and a confidence level for detected sets.
- Notes, photos or video links, and coach comments.

### 10.4 How the Data Is Transmitted

1. **Capture:** the Watch or iPhone records the workout using a workout session, so heart rate and motion keep recording even if the screen is off.
2. **Local save first:** every workout is saved on the device immediately, so nothing is lost if the signal is weak at the ground, track or gym.
3. **Apple Health:** with the athlete's permission, the workout is written to Apple Health as a workout with its heart rate, distance and energy samples, so it appears in the Health and Fitness apps and can be read by other apps the athlete chooses.
4. **Backend sync:** the workout is queued and uploaded in the background with retry. Each record has a unique ID, so repeated uploads never create duplicates.
5. **Coach view:** the coach's iPad receives the new session in near real time, only if the athlete has shared data with that coach.
6. **Processing:** the backend updates training load, personal bests, weekly summaries, readiness and alerts.
7. **Export:** the athlete can export history as CSV, and workouts as standard files (such as FIT or GPX) where the sport records a route.

Workouts recorded by other watches and apps are imported through the routes in Section 9 and matched to the planned session, so the athlete only needs to confirm them.

### 10.5 History and Progress

- Calendar and list history with filters by sport, event and session type.
- Personal bests per event and per exercise.
- Weekly and monthly summaries, streaks, and trend charts for each sport's key metrics.
- Planned versus completed training, with coach comments on individual sessions.
- Private by default: sharing with a coach or team is an explicit choice.

### 10.6 Mapping to Apple Health Workout Types

Apple Health has a fixed list of workout types, so each Anurja sport is mapped to the closest one. Track and field events map to track and field or running, archery, badminton, basketball, cricket, cycling, swimming, volleyball and yoga map to their own types, football maps to soccer, karate and silambam map to martial arts, kickboxing maps to kickboxing, powerlifting maps to traditional strength training, and rope skipping maps to jump rope. Equestrian, diving and chess have no exact match for every case, so they are saved under the closest type or as "other", with the sport name kept inside Anurja. The mapping is checked against Apple's current list when each version is built.

## 11. Core Modules

### 11.1 Training Plan and Logging

Sport-specific programs (sprinter, wrestler, swimmer, weightlifter and so on) with periodisation phases, built from the sport library (see Section 5) and the equipment and exercise library (see Section 8). Coaches assign plans, athletes log sessions, and the app tracks planned versus completed load.

### 11.2 Nutrition and Hydration

Meal, macro and fluid logging with fast entry. Competition and training-day targets are set by the coach or nutritionist. A strong Indian food database is a priority.

### 11.3 Daily Activity and Recovery

Steps, active energy, sleep stages, resting heart rate and HRV imported automatically from Apple Watch, other watches and straps (see Section 9) and other HealthKit sources.

### 11.4 Vitals Trends

Heart rate, blood pressure and glucose displayed as trends. Glucose and blood pressure usually come from third-party devices such as CGMs and BP cuffs that write into Apple Health, so Anurja reads them from HealthKit rather than integrating every vendor.

### 11.5 Readiness Score

A daily 0 to 100 score with an explanation of what drove it. A starting model, to be tuned with real athlete data:

| Input | Illustrative weight |
|:------|:--------------------|
| Sleep duration and quality | 25% |
| HRV versus personal baseline | 25% |
| Resting heart rate versus baseline | 15% |
| Recent training load (acute versus chronic) | 20% |
| Nutrition and hydration adherence | 10% |
| Environment (sleep room, heat exposure) | 5% |

The score always shows *why* it moved, so athletes and coaches can trust and challenge it.

### 11.6 Alerts

Personalised thresholds based on the athlete's own baseline, not generic population limits. Alerts are framed as "worth a look," not as diagnoses.

### 11.7 Coach and Team Management

Roles and permissions (athlete, coach, support staff, admin), squad groups, and athlete-controlled data sharing.

## 12. Technical Architecture

**Client**

- SwiftUI multiplatform codebase for iPhone and iPad, with an Apple Watch companion.
- Adaptive layout: `NavigationStack` on iPhone, `NavigationSplitView` on iPad.
- Shared Swift package for models, readiness scoring, HealthKit access, Home logic and the backend client.

**Apple frameworks**

- **HealthKit:** heart rate, HRV, sleep, workouts, blood pressure, blood glucose, nutrition and activity.
- **HomeKit (Home framework) and Matter:** reading sensors, running scenes, creating automations.
- **WidgetKit and ActivityKit:** Home Screen and Lock Screen widgets, Live Activities for sessions.
- **App Intents and Siri:** "Log 500 ml water," "Start leg day," "Run recovery scene."
- **Core NFC:** gym check-in and station start.
- **GymKit and Core Bluetooth:** supported cardio equipment (GymKit, Bluetooth FTMS), power and speed sensors, heart rate straps and watches that broadcast heart rate.
- **HealthKit workout sessions and WatchConnectivity:** live heart rate and motion on Apple Watch, and fast watch-to-phone communication.
- **VisionKit and Core NFC:** scanning QR codes and NFC tags on equipment.
- **MediaPipe Tasks Vision (Pose Landmarker), AVFoundation and Core ML:** on-device camera pose detection, camera capture, and the trained exercise recognition model, together with Core Motion data from the watch.
- **Charts:** trend visualisation.
- **Background tasks and push notifications:** syncs and alerts.

**Backend**

- Supabase or Firebase for authentication, database, storage and real-time sync between athlete and coach devices.
- Role-based access control and row-level security so a coach sees only the athletes who shared data with them.
- A **device ingestion and normalisation layer** receives data from HealthKit, vendor APIs, aggregators and file imports, converts it to the internal data model, applies source-priority and de-duplication rules, and stores device metadata.
- An **equipment and exercise service** holds the catalog, exercise library, gym-specific equipment lists and QR or NFC tag mappings.
- Raw HealthKit data is processed on device where possible. Only the summaries the athlete consents to share are uploaded.

**Data flow**

1. Wearables, gym equipment and sensors write to Apple Health, connect over Bluetooth or vendor cloud services, or send data to the Home.
2. Anurja on the iPhone and Apple Watch reads HealthKit, equipment and Home data, and the backend ingests vendor cloud data.
3. The app computes daily metrics and the readiness score.
4. Consented summaries sync to the backend.
5. The coach's iPad receives updates in near real time.
6. Plans and scene changes flow back to the athlete's iPhone, widgets and the Home.

## 13. Privacy, Security and Compliance

- **Consent first:** granular, revocable permissions per data type and per coach.
- **Athlete owns the data:** an athlete can stop sharing with a coach at any time.
- **Encryption** in transit and at rest, with minimal retention.
- **India's DPDP Act** applies to personal and health data. Plan for GDPR if you expand abroad, and HIPAA-style practices if you serve clinical partners.
- **Minors:** many state and zonal athletes are under 18. Parental consent flows are essential.
- **Medical positioning:** present Anurja as monitoring and training support, not diagnosis or treatment. Include clear in-app disclaimers, and obtain legal advice on whether any feature could be treated as a medical device.
- **Home security:** control only accessories the user has explicitly authorised, never expose camera or lock controls without strong confirmation, and respect the permissions of other household members.

## 14. Key Risks and How to Handle Them

| Risk | Mitigation |
|:-----|:-----------|
| Logging fatigue | Automate imports, use saved meals and templates, keep any entry under a minute |
| Noisy wearable BP and glucose data | Show trends and ranges, flag data quality, avoid hard absolute thresholds |
| Overreliance on the readiness score | Show the reasons, let coaches override, label it as guidance |
| Smart-home hardware cost and setup friction | Make Home view optional, publish a recommended hardware list and setup guide |
| Accessory compatibility | Support HomeKit and Matter accessories only, and test a fixed starter kit |
| Privacy concerns with minors | Parental consent, strict sharing controls, minimal data |
| Equipment fragmentation: many machines are not connected | Three-layer design so every machine is covered by the library and quick logging, with connections added as a bonus |
| Wearable brand differences and restricted vendor APIs | Normalisation layer, per-device baselines, start with the brands pilot athletes actually use, aggregator as an option |
| Watch-based rep counting is only an estimate | Label it as estimated, always allow edits, prefer connected sensors where available |
| Sport profiles may not match how coaches actually train | Validate each profile with a coach of that sport, let coaches edit metrics and templates |
| Weight-class sports can encourage unsafe weight cutting | Track trends and hydration, flag rapid changes, never suggest dehydration or crash cuts |
| Everyday users with undiagnosed health conditions or injuries | Pre-exercise health questionnaire, conservative progression, clear advice to see a doctor, supportive-not-medical wording confirmed by legal review |
| Serving two audiences with one app | Two modes (Everyday and Athlete) on the same engine, with simple defaults for everyday users and advanced tools unlocked when chosen |
| Camera detection is less accurate in poor lighting, crowded gyms or with blocked views | Setup guidance, confidence levels, editable results, assisted mode and watch-only fallback |
| Camera use raises privacy concerns in shared gyms | On-device processing, no video saved by default, athlete selection, clear camera indicator, consent for any saved clips |
| Exercise recogniser needs real labelled data | Start with a few common exercises, collect consented labelled recordings, evaluate on people not seen in training |
| Single-platform limitation | Accept iOS-only at launch, validate with a pilot before considering Android |

## 15. Roadmap

**Phase 1: MVP (months 1 to 3), iPhone and Apple Watch.** HealthKit sync, Apple Watch app with live heart rate and set logging, preloaded sport library for the starter sports, training type library and starter programs, Everyday Fitness Mode with goal-based onboarding, workout logging in the modes in Section 10, equipment and exercise library with QR or NFC tags, meal and hydration log, vitals trends, basic readiness score, athlete accounts. Pilot with one academy or team.

**Phase 2: Coach layer (months 3 to 5), iPad.** Squad dashboard, athlete deep-dive, plan builder using the equipment library, role-based sharing, alerts, and live heart rate from any watch or strap that broadcasts over Bluetooth.

**Phase 3: Glanceable and more wearables (months 5 to 7).** Home Screen and Lock Screen widgets, Live Activities, Siri shortcuts, and cloud integrations for the one or two other watch brands most used by pilot athletes (or an aggregator service). Camera and watch exercise detection is piloted here for a small set of common exercises in assisted mode, then widened.

**Phase 4: Connected gym (months 7 to 10).** Connected equipment (GymKit, Bluetooth fitness machines, rowers, power sensors), then Home view at the athlete's home (sleep room sensors, Recovery Night and wake-up scenes) and in the gym (session scenes, live conditions, NFC check-in, heat alerts), plus equipment utilisation insights for gym owners.

**Phase 5: Intelligence and partnerships (month 10 onward).** Smart strength machine and bar-speed partnerships, personalised readiness models, load forecasting, injury-risk indicators, nutritionist and physio workflows, and expansion to more sports and regions.

## 16. Success Metrics

- Daily active athletes and everyday users, and logging streaks
- Share of everyday users who complete three or more workouts a week for eight weeks
- Share of sessions logged against the plan
- Time taken to log a meal or workout (target: under one minute)
- Coach weekly active use
- Athletes and gyms with Home view enabled
- Share of sets logged automatically (from connected equipment or watches) versus manually
- Share of athletes with a connected watch, by brand
- Correlation between readiness score and coach-rated session quality
- Retention at 30 and 90 days within pilot teams

## 17. Business Model Options

- **Academy and team subscription** (per athlete per month), the primary model, since coaches see the most value.
- **Gym facility tier** that adds the Home integration, check-in and conditions monitoring.
- **Consumer subscription** for everyday users: a free tier with core logging, and a paid tier with full programs, nutrition guidance, advanced trends and wearable integrations.
- **Personal trainer plan** (per trainer, with a client limit) for managing clients and selling programs.
- **Free athlete tier** with core logging, upgraded when connected to a coach.
- **Partnerships** with sports federations, sports science centres and smart-home or wearable vendors.

## 18. Immediate Next Steps

1. Pick one sport and one pilot academy.
2. List every piece of equipment in the pilot gym and mark which can transmit data.
3. Survey the pilot athletes on which watches and straps they use, and rank brands by how many athletes use each.
4. Interview 8 to 10 everyday gym members and 2 personal trainers about what they want from a fitness app, and test the Everyday Fitness onboarding with them.
5. Plan data collection for exercise detection: pick the first 5 to 8 exercises, record consented sessions from many people and camera angles, and label them.
6. Review the starter sport profiles with a coach for each sport in the pilot, and fix the metrics and exercises that do not match real training.
7. Interview 5 athletes and 2 coaches about their current routine and the data they wish they had.
8. Design the readiness score inputs with a sports scientist.
9. Build the iPhone MVP with HealthKit sync.
10. Decide the starter smart-home kit for the Home view pilot (a hub, one temperature and humidity sensor, smart lighting, and a smart plug or AC controller).
11. Get legal advice on DPDP compliance, minors' consent and medical-claim wording.

*Anurja: train with data, recover with intent, compete with confidence.*
