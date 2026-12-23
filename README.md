# Train

**Train: Built to Endure** (formerly *Hybrid AIthletics*, see [ADR 2](docs/adrs/2-rebrand-to-train.md)) is a free iOS app for planning and tracking hybrid training: endurance and strength as equal partners. It is a *personal* fitness application, explicitly without social aspects to support the notion that our fitness journies should not be built on comparison but through self-motivation to reach our own health and fitness goals.

The app helps plan weekly training routines, record completed workouts, and track mileage over time. It also provides dynamic exercise program insights and suggestions utilizing onboard AI. We explicitly opt to use small language models which can run entirely on your own mobile device for several key reasons:

1. We believe that you should always have complete ownership of your data. Your health data will never be shared with an AI provider / company through any API; it never leaves your phone (though, we do support ICloud storage, but this is highly secure and not shared with 3rd parties).
2. We want you to feel comfortable getting AI insights on your training as often as possible, without worrying about environmental impact: your usage is not adding to the plethora of data centers using energy and water; it's all on-device with lightweight AI models.
3. We will always maintain a **zero-subscription model**. We are tired of the subscription economy, too, and want to provide a highly-functional tool to aid you in your health and endurance competition journey, that will keep you performing at your peak for years to come.

We don't withhold any features from the free app. Upgrade one time only to support the creators and unlock an ad-free experience. Forever.

## Features

The app has three tabs: **Home**, **Cardio** and **Strength**. Cardio and Strength each split into **Plan | Progress**, so the two disciplines work the same way. A gear on every tab opens Settings.

### Home
- **Today's training** — the day's planned aerobic sessions and strength lane, with quick record and "Log Lift" shortcuts
- **Coach entry** — a card that opens the AI coach conversation, plus a mic button for voice-first entry (see [AI Coach](#ai-coach))

### Cardio → Plan
- **Weekly calendar** with one swimlane per day, ordered from your configured week-start day (Settings)
- **Drag-and-drop** to reschedule exercises between days
- **Mileage header** showing planned vs. completed miles for the current week with progress indicator
- **Record workouts** via the checkmark button on any exercise — pre-fills from the plan, all fields editable
- **Recurring series** — schedule an exercise to repeat on a cadence until an end date, optionally progressing every N occurrences; each occurrence is a real, individually editable session
- **Exercise types**: Run, Long Run, Tempo Run, Interval Run, Easy Run, Recovery Run, Walk, Bike, Swim, Hike, Elliptical, Other

### AI Coach
- **On-device, conversational running coach** powered by Google's Gemma 4 E2B running locally via [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm), reached from the Home tab by typing or by voice
- Sees the last four weeks of recorded workouts — including two optional radial-dial ratings, **"How did it feel?" (1–5, Very Weak → Very Strong)** and **"How hard was it?" (RPE 1–10)** — the next two weeks of scheduled exercises, and your weekly strength board
- **Acts through tool calls you approve**: it can propose changes to a planned session, record a workout you describe, program a strength day, or move/remove/offload a strength exercise. Nothing changes until you tap Accept
- **Fully offline** after the model download, no API calls, no subscription
- Model weights (~4.3 GB) download from Hugging Face only when you choose to from the coach screen, then stay cached for offline use

See [docs/AI_COACH.md](docs/AI_COACH.md) for the contributor guide.

### Strength → Plan
- **Kanban-style weekly board** — one lane per weekday, each with an active Plan section and an Offloaded holding section; drag cards to reorder, move between days, or offload
- **Exercise library** of 100 bundled exercises plus your own custom entries, filterable by muscle group, with optional sets × reps plans
- **Lift records** owned by the lift, not the card: each lift is tracked by weight, reps, time or distance, a session can be logged as just "done", and weight/reps records say which number they are (max, average, first/last/min set)
- **Strength → Progress** is a placeholder for now; lift charts and personal bests are coming
- See [docs/STRENGTH_TRAINING.md](docs/STRENGTH_TRAINING.md)

### Cardio → Progress
- **Summary stats**: all-time, year-to-date, and month-to-date mileage
- **Monthly calendar** with colored workout indicators and day-tap detail popovers
- **Paginated workout log** sorted by most recent, with lazy-loading scroll
### Settings
- **Training week** start day and **units**
- **Data**: CSV export/import and Apple Health import
- **Google Sheets Sync** — opt-in auto export of the entire workout history to a personal Google Sheet on every add/edit/delete (one-way; the sheet is overwritten on every save). See [docs/CONNECTIONS.md](docs/CONNECTIONS.md) for setup.

## Tech Stack

| Component | Technology |
|-----------|-----------|
| UI | SwiftUI |
| Data | SwiftData |
| Sync | CloudKit (automatic via SwiftData) |
| On-device LLM | MLX-Swift + Gemma 4 E2B (4-bit, downloaded on first use) |
| Testing | Swift Testing framework |
| Min iOS | 17.0 |

## Project Layout

```
Train/
  Models/           SwiftData @Model classes and enums
  Config/           ModelContainer factory, environment keys (units, week start, aiCoach, coachChat, …), UI test fixtures
  Extensions/       Date arithmetic, distance/duration/pace and weight formatting
  Resources/        Bundled strength exercise library (JSON)
  Services/
    AICoach/          On-device coach: service protocol, MLX implementation, chat store, proposal applier, speech-to-text
    ExercisePlanner/  Recurring series generation and bulk edits
    ExerciseLibrary/  Strength exercise library providers
    GoogleSheetsSync/ Google Sheets export
    HealthKitImport/  Apple Health import
    WorkoutCSV/       CSV import/export
  Views/
    Home/             Today's training, coach entry card, coach chat
    AerobicTraining/  Weekly calendar, exercise cards, add/record sheets
    Strength/         Weekly strength board, exercise library
    History/          Summary stats, monthly calendar, workout list, charts
    Settings/         Preferences (units, week start)
    Shared/           Cross-tab form sections and rating dials
  ContentView.swift   Root TabView
  TrainApp.swift  App entry point (injects services)
Packages/AICoachCore/ Shared coach library: prompt builder, tools, decoder, generation config
Packages/AICoachRuntime/ Coach model runtime (MLX): model preset, download, generation loop
Evals/                AI coach evals against the real model on Metal (see docs/EVALS_GUIDE.md)
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for architecture documentation, [docs/AI_COACH.md](docs/AI_COACH.md) for the AI coach contributor guide, [docs/EVALS_GUIDE.md](docs/EVALS_GUIDE.md) for running and extending the coach evals, [docs/DATA_MODEL.md](docs/DATA_MODEL.md) for an in-depth data model reference, [docs/adrs/](docs/adrs/) for architectural decision records, [docs/MOBILE_TESTING.md](docs/MOBILE_TESTING.md) for testing on a physical iPhone, and [docs/RELEASING.md](docs/RELEASING.md) for App Store publishing instructions.

## Building

Open `Train.xcodeproj` in Xcode 15+ and build for an iOS 17+ simulator or device.

### AI Coach Model

The AI coach model (~4.3 GB, Gemma 4 E2B 4-bit) is not bundled. It downloads from Hugging Face when the user taps Download on the coach screen (never automatically) and is cached locally for offline access. No developer setup is required — `Packages/AICoachRuntime/Sources/AICoachRuntime/ModelLoading.swift` supplies the Hugging Face downloader, since mlx-swift-lm 3.x no longer bundles one.

> **Note:** The app compiles, runs, and passes all tests without any model present. All unit tests use `StubAICoachService`.

### CloudKit Setup

SwiftData syncs to the athlete's private CloudKit database in the container **`iCloud.com.bradlet.train`**, declared in `Train/Train.entitlements`. It was registered by adding the iCloud (CloudKit), Push Notifications and Background Modes → Remote notifications capabilities to the Train target in Xcode (Signing & Capabilities). Sync currently runs in **Debug builds only** (the development environment); Release and TestFlight builds stay local until the production schema is deployed (#30). Once deployed, the schema is additive only; see the CloudKit note in `CLAUDE.md` before changing a model.

## Google Sheets Sync Setup

Setup (the GCP project script, the OAuth console checklist, and the `Info.plist` wiring) lives in [docs/CONNECTIONS.md](docs/CONNECTIONS.md).

## Testing

Train has four layers of tests. Most of the app's logic lives in the `TrainCore` package, so the fastest suite covers the most, and only code that needs the app or the simulator is tested there.

| Suite | Where | What it covers | Runs on | Framework |
|-------|-------|----------------|---------|-----------|
| **TrainCore** | `Packages/TrainCore/Tests` | The app's logic and data model: every `@Model`, strength, plans, placement, CSV/import, progress maths, widget snapshots. Also guards the architecture (`ImportBoundaryTests`), the CloudKit schema (`SchemaPinTests`) and every bundled preset and library entry. | Mac, no simulator (~1,300 tests, < 1 s) | Swift Testing |
| **AICoachCore** | `Packages/AICoachCore/Tests` | The coach's prompt builder, tool schemas and the validating tool-call decoder. | Mac (< 1 s) | Swift Testing |
| **AICoachRuntime** | `Packages/AICoachRuntime/Tests` | The model runtime without a model: event mapping, download-progress maths, the cached-weights check. | Mac (< 1 s) | Swift Testing |
| **CoachEvalKit** | `Evals/Tests` | The eval harness itself: scenarios, expectations, run records, and `PinnedVersionsTests`, which fails when the Evals pins drift from the app's MLX stack. | Mac (< 1 s) | Swift Testing |
| **TrainTests** | `TrainTests/` | App-only code: views, colours, HealthKit, Google Sheets, the coach adapter, `@Observable` services, and `BundledResourcesInAppTests` (TrainCore's resources ship in the app). | iOS Simulator | Swift Testing |
| **TrainUITests** | `TrainUITests/` | Functional, multi-step flows driven through the real UI (record a workout, apply a plan, drag cards on the strength board, …). The app launches with `-uiTestSeed`: an in-memory store with fixed fixtures and stubbed coach, speech and Health services. | iOS Simulator (slowest: several minutes) | XCTest + XCUITest |
| **Coach evals** | `Evals/` | Graded scenarios against the real production model on the Mac's GPU. A quality score you compare between runs, not a pass/fail gate. See [docs/EVALS_GUIDE.md](docs/EVALS_GUIDE.md). | Mac + Metal (first run downloads ~4.3 GB) | `coach-eval` CLI |

No test needs the coach model except the evals: the app and its tests use `StubAICoachService`.

### Commands

```bash
# Logic and data model: run this first, it's the fastest feedback
cd Packages/TrainCore && swift test
cd Packages/TrainCore && swift test --filter PlanCalendarTests   # one suite

# Coach packages and the eval harness (no model)
cd Packages/AICoachCore && swift test
cd Packages/AICoachRuntime && swift test
cd Evals && swift test

# App unit tests (needs the simulator)
xcodebuild test -scheme Train \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:TrainTests

# All UI tests
xcodebuild test -scheme Train \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:TrainUITests

# Just one UI test: -only-testing:<Target>/<Class>/<testMethod>
xcodebuild test -scheme Train \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:TrainUITests/StrengthLibraryUITests/testDuplicatingToAnotherDayKeepsTheCard

# One UI test class (drop the method)
xcodebuild test -scheme Train \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:TrainUITests/HistoryUITests

# Coach evals against the real model
cd Evals && ./coach-eval run --samples 3
cd Evals && ./coach-eval run --save --note "…"   # then ./coach-eval compare

# Validate a plan file outside the app (.trainplan or bare preset JSON)
cd Packages/TrainCore && swift run plan-lint path/to/plan.trainplan
```

**Parallel UI runs.** By default `xcodebuild` spreads the UI tests over several simulator clones. That's faster, but on a busy Mac some tests miss their 5-second waits and fail, then pass when run alone. If a failure doesn't reproduce on its own, re-run with `-parallel-testing-enabled NO` (slower, steadier) before treating it as a bug.

**Running a single UI test.** The full UI suite takes minutes, so while you're working on something, run one test that covers it. Each file in `TrainUITests/` is a class named after the file (`HomeUITests.swift` → `HomeUITests`), and its tests are the `func test…()` methods inside. Copy them into `-only-testing:TrainUITests/<Class>/<testMethod>` as above. `-only-testing` can be repeated to run a few chosen tests together. To list every UI test name:

```bash
grep -ho "func test[A-Za-z0-9_]*" TrainUITests/*.swift | sed 's/func //'
```

The same pattern works for one app unit test (`-only-testing:TrainTests/<Suite>/<test>()`). The Swift packages use `swift test --filter <Suite>` or `--filter <Suite>/<test>`. In Xcode, click the diamond beside any test to run just that one. Cmd+U runs TrainTests and TrainUITests on the selected simulator. Add `-resultBundlePath /path/to/run.xcresult` to an `xcodebuild` command to keep the results, then open them in Xcode or read them with `xcrun xcresulttool`.

## Distance Units

All distances are stored internally in miles. A central `AppConfiguration` model controls display units (miles or kilometers), propagated via a SwiftUI `EnvironmentKey`. To switch to metric, update `AppConfiguration.useMetricUnits` — all views react automatically.

## License

This project is licensed under the [MIT License](LICENSE) with the [Commons Clause](https://commonsclause.com/) condition. You are free to view, fork, modify, and contribute to the source code, but you may not sell the software or any product substantially derived from it. See the [LICENSE](LICENSE) file for full terms.
