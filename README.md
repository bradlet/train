# Train

**Train: Built to Endure** (formerly *Hybrid AIthletics*, see [ADR 2](docs/adrs/2-rebrand-to-train.md)) is a free iOS app for planning and tracking hybrid training. Its core belief: consistent aerobic *and* strength training keeps athletes of every level healthier, less injury-prone, and performing better much later in life, so endurance and strength are equal partners. It is a personal app, with no social features: fitness should come from self-motivation, not comparison.

The app helps plan weekly training routines, record completed workouts, and track progress over time. It also provides dynamic exercise program insights and suggestions utilizing onboard AI. We explicitly opt to use small language models which can run entirely on your own mobile device for several key reasons:

1. We believe that you should always have complete ownership of your data. Your health data will never be shared with an AI provider / company through any API; it never leaves your phone (though, we do support iCloud storage, but this is highly secure and not shared with 3rd parties).
2. We want you to feel comfortable getting AI insights on your training as often as possible, without worrying about environmental impact: your usage is not adding to the plethora of data centers using energy and water; it's all on-device with lightweight AI models.
3. We will always maintain a **zero-subscription model**. We are tired of the subscription economy, too, and want to provide a highly-functional tool to aid you in your health and endurance competition journey, that will keep you performing at your peak for years to come.

We don't withhold any features from the free app. Upgrade one time only to support the creators and unlock an ad-free experience. Forever.

## Features

The app has three tabs: **Home**, **Cardio** and **Strength**. Cardio and Strength each split into **Plan | Progress**, so the two disciplines work the same way. A gear on every tab opens Settings.

### Home
- **Today**: the day's cardio and lifts, with a done/rest-day badge, quick record, and a strength-only **Log lifts as planned** button in the Strength header
- **Still to do this week**: earlier lifts this week you haven't recorded yet
- **Hybrid week strip**: both disciplines side by side, with gentle hints (legs before a key day, a missing recovery day)

### Cardio → Plan
- **Weekly calendar** with one swimlane per day, ordered from your configured week-start day (Settings)
- **Drag-and-drop** to reschedule exercises between days
- **Training / All mileage rings** for the week (done is green, partway a dulled green; never a pressure colour)
- **Record workouts** via the checkmark button on any exercise — pre-fills from the plan, all fields editable
- **Recurring series** — schedule an exercise to repeat on a cadence until an end date, optionally progressing every N occurrences; each occurrence is a real, individually editable session
- **Exercise types**: Run, Long Run, Tempo Run, Interval Run, Easy Run, Recovery Run, Walk, Bike, Swim, Hike, Elliptical, Race, Other

### Cardio → Progress
- **Summary stats**: all-time, year-to-date, and month-to-date mileage
- **Training / All / family pills** to scope stats and charts
- **Monthly calendar** with colored workout indicators and day-tap detail popovers
- **Workout log** sorted by most recent, in pages of 10

### Strength → Plan
- **Kanban board** per weekday (Plan + Offloaded). **Drag** to reorder, move or duplicate to another day, offload, or hold over another card to make a **superset**
- **Exercise library** of bundled exercises plus your own, each with a **form guide** (steps, cues, common mistakes)
- **Movement groups**: plan "a hinge" and rotate through its lifts
- **Targets and nudges**: the plan nudges, and you decide; mark a **light session** any time
- **Run-aware placement**: key-day markers and an **Arrange** sheet that keeps heavy legs away from your hard cardio days
- **Lift records** owned by the lift, not the card: each lift is tracked by weight, reps, time or distance, a session can be logged as just "done", and weight/reps records say which number they are (max, average, first/last/min set)
- See [docs/STRENGTH_TRAINING.md](docs/STRENGTH_TRAINING.md)

### Strength → Progress
- Per-lift charts in the lift's own measurement, personal bests, session history, and group rotation

### Training Plans
Goal-first library of built-in plans (race prep, base, strength, hybrid), plus your own custom plans.
- Apply replaces your schedule in the plan's span, with an optional backup you can restore
- Plans nudge and never change your targets on their own; light weeks cut volume, never load
- **Repeat a week**, **This Week Only** edits for a busy week, and Reset to Plan Default
- Share any plan or your own schedule as an open `.trainplan` file

### Widgets
- **Today widget** (Home Screen): today's cardio and lifts and what's done

### Settings
- **Training week** start day, **units**, and **My Training** (which types count toward training)
- **Connections**: Google Sheets, CSV with auto-export, Apple Health import with new-workout notifications ("Using a Garmin watch?" tip), and import history with Undo. See [docs/CONNECTIONS.md](docs/CONNECTIONS.md) for setup.

## Tech Stack

| Component | Technology |
|-----------|-----------|
| UI | SwiftUI |
| Data | SwiftData |
| Logic package | TrainCore (Foundation + SwiftData only) |
| Sync | CloudKit via SwiftData (Debug builds only until #30) |
| On-device LLM | MLX-Swift + Gemma 4 E2B (4-bit, downloaded on first use) |
| Testing | Swift Testing (unit), XCTest + XCUITest (UI) |
| Min iOS | 17.0 |

Distances are stored in miles; display follows your units setting. See [Distance units: a gotcha](#distance-units-a-gotcha) before importing a file.

## Project Layout

```
Packages/
  TrainCore/        The app's logic and data model (swift test on the Mac): every @Model,
                    strength, plans, placement, CSV/import, progress maths, bundled resources
  AICoachCore/      Shared coach library: prompt builder, tools, decoder, generation config
  AICoachRuntime/   Model runtime (MLX): model preset, download, generation loop
Train/
  Config/           ModelContainer factory (CloudKit), environment keys, UI test fixtures
  Models/           App-side styling of TrainCore types (colours, icons)
  Services/         App services: AICoach, Connections, GoogleSheetsSync, HealthKitImport,
                    WeekEdit, Widgets, WorkoutCSV, PlanRouter
  Views/
    Home/             Today, hybrid week, quick record
    Cardio/           Cardio tab host (Plan | Progress)
    AerobicTraining/  Cardio → Plan: weekly calendar, exercise cards, add/record sheets
    History/          Cardio → Progress: stats, calendar, workout list, charts, imports
    Strength/         Strength tab host, board, library, form guides, Strength → Progress
    Plans/            Plan library, plan page, custom plan editor, plan files
    WeekEdit/         This Week Only lever, bar and card menu
    Settings/         Preferences and Connections
    Shared/           Cross-tab building blocks (forms, dials, review sheet, toasts)
  ContentView.swift   Root TabView
  TrainApp.swift      App entry point (injects services)
TrainWidgets/       WidgetKit extension
TrainTests/         App unit tests (simulator)
TrainUITests/       Functional UI tests (simulator)
Evals/              AI coach evals against the real model on Metal (see docs/EVALS_GUIDE.md)
scripts/            App icon generator, GCP bootstrap, store inspection
```

Further docs:
- [docs/CORE_GUIDE.md](docs/CORE_GUIDE.md): start here as a contributor (TrainCore, written for engineers new to Swift)
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): architecture
- [docs/DATA_MODEL.md](docs/DATA_MODEL.md): data model reference
- [docs/CONNECTIONS.md](docs/CONNECTIONS.md): imports, exports and sync
- [docs/research/](docs/research/): the training evidence behind presets and rules
- [docs/AI_COACH.md](docs/AI_COACH.md), [docs/EVALS_GUIDE.md](docs/EVALS_GUIDE.md), [docs/MODEL_UPGRADE.md](docs/MODEL_UPGRADE.md): the on-device model and its evals
- [docs/INSPECTING_DATA.md](docs/INSPECTING_DATA.md): looking inside a store
- [docs/MOBILE_TESTING.md](docs/MOBILE_TESTING.md): testing on a physical iPhone
- [docs/RELEASING.md](docs/RELEASING.md), [docs/APP_STORE.md](docs/APP_STORE.md): publishing
- [docs/adrs/](docs/adrs/): architectural decision records

## Building

Open `Train.xcodeproj` in the latest Xcode (currently 27.2, Swift 6.4) and build for an iOS 17+ simulator or device. The docs and test commands assume an iPhone 17 Pro simulator.

### On-Device Model

The model (~4.3 GB, Gemma 4 E2B 4-bit) is not bundled. It downloads from Hugging Face only when the user asks for it (never automatically) and is cached locally for offline access. No developer setup is required — `Packages/AICoachRuntime/Sources/AICoachRuntime/ModelLoading.swift` supplies the Hugging Face downloader, since mlx-swift-lm 3.x no longer bundles one.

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

# UI tests: the shared Train test plan runs them on one simulator (see "Steadier UI runs")
# Just one UI test: -only-testing:<Target>/<Class>/<testMethod>
xcodebuild test -scheme Train \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:TrainUITests/StrengthLibraryUITests/testDuplicatingToAnotherDayKeepsTheCard

# One UI test class (drop the method)
xcodebuild test -scheme Train \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:TrainUITests/HistoryUITests

# The full UI suite (slow: save it for before a release or a big change)
xcrun simctl shutdown all
xcodebuild test -scheme Train \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:TrainUITests

# Coach evals against the real model
cd Evals && ./coach-eval run --samples 3
cd Evals && ./coach-eval run --save --note "…"   # then ./coach-eval compare

# Validate a plan file outside the app (.trainplan or bare preset JSON)
cd Packages/TrainCore && swift run plan-lint path/to/plan.trainplan
```

**Steadier UI runs.** UI tests fail for reasons that have nothing to do with the app when the Mac is overloaded. XCTest then reports "Timed out while synthesizing event", "Timed out while evaluating UI query", or a runner that never starts ("Timed out while loading Accessibility"). Running UI tests on as many simulator clones as the Mac allows (Xcode's default without a test plan) has pushed a 14-core Mac's load average past 300 and failed a different random set of tests on every run. To keep runs consistent, even if slower:

1. **Run on one simulator.** The shared `Train.xctestplan` (the scheme's default test plan, so Xcode's Cmd+U and `xcodebuild` both use it) runs TrainTests in parallel and TrainUITests on one simulator, with English (US) and screenshots kept only for failures. Don't override it with `-parallel-testing-enabled YES`.
2. **Run a subset, not the whole suite.** Pick the classes or tests that cover what you changed (see below). Save the full suite for before a release or a broad change.
3. **Start from a quiet Mac and clean simulators.** Close other builds, simulators and heavy apps, and run `xcrun simctl shutdown all` first to clear clones left over from earlier runs. If the runner still won't start, erase the simulator in Xcode's Devices window (or `xcrun simctl erase <udid>`). This wipes that simulator's data.
4. **Check a failure alone before calling it a bug.** If a test fails in a bigger run but passes when re-run by itself, either the run was overloaded or an earlier test left the simulator changed. Look at the failure's screenshot in the result bundle: a run once failed seven tests because the simulator had been left in landscape. If it keeps failing alone, it's real.
5. **Animations are off and the simulator stays portrait.** Seeded launches turn UIKit animations off, so sheets and pushes appear at once, and no test leaves the device rotated.
6. **Waits are long.** Every wait a test asserts on uses `UITimeout.standard` (15 s), which a passing test never sits out.
7. **Don't retry failures automatically** (Xcode's Retry on Failure). It hides flaky tests instead of fixing them. To check whether a test is flaky, run it several times in a row with `-test-iterations 10 -run-tests-until-failure`.

**Running a single UI test.** The full UI suite takes minutes, so while you're working on something, run one test that covers it. Each file in `TrainUITests/` is a class named after the file (`HomeUITests.swift` → `HomeUITests`), and its tests are the `func test…()` methods inside. Copy them into `-only-testing:TrainUITests/<Class>/<testMethod>` as above. `-only-testing` can be repeated to run a few chosen tests together. To list every UI test name:

```bash
grep -ho "func test[A-Za-z0-9_]*" TrainUITests/*.swift | sed 's/func //'
```

The same pattern works for one app unit test (`-only-testing:TrainTests/<Suite>/<test>()`). The Swift packages use `swift test --filter <Suite>` or `--filter <Suite>/<test>`. In Xcode, click the diamond beside any test to run just that one. Cmd+U runs TrainTests and TrainUITests on the selected simulator. Add `-resultBundlePath /path/to/run.xcresult` to an `xcodebuild` command to keep the results, then open them in Xcode or read them with `xcrun xcresulttool`.

## Distance units: a gotcha

Train stores every distance in **miles** and converts for display, so changing your units setting never changes a recorded workout: a 10 km run stays 10 km and simply shows as 6.21 mi.

Files are different. **A cardio CSV's `distance` column carries no unit**:
- **Export** (CSV, auto-export, Google Sheets) writes distances in your units setting *at the time of export*.
- **Import** reads them in the unit picked on the confirmation sheet, which starts on your units setting. With km set, a `100` imports as 100 km (stored as 62.14 mi); with miles set, as 100 miles.

So a file exported with km set, then imported with miles set, is read 1.6× too long unless you switch **Cardio Distance Unit** on the import sheet. Strength CSVs are safe: each row names its own unit (`lb`, `kg`, `yd`, `m`, …).

## License

This project is licensed under the [MIT License](LICENSE) with the [Commons Clause](https://commonsclause.com/) condition. You are free to view, fork, modify, and contribute to the source code, but you may not sell the software or any product substantially derived from it. See the [LICENSE](LICENSE) file for full terms.
