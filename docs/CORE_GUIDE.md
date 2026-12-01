# Contributing to TrainCore: a Swift guide for new contributors

TrainCore (`Packages/TrainCore`) holds Train's logic and data model: the SwiftData models, the strength and training-plan rules, the run-aware placement engine, CSV import, and the date and unit maths the iOS app is built on. It is an ordinary Swift package with no UI, so you can build it, change it and test it on a Mac in seconds. You don't need a simulator, an Apple developer account or the Xcode project.

This guide is for engineers who are fluent in another language (TypeScript, Kotlin, Python, Go…) but new to Swift. It teaches the parts of the language you'll meet here using TrainCore's own code, and finishes with three hands-on exercises.

## 1. Five-minute start

You need a Swift toolchain. The easiest way to get one is Xcode from the Mac App Store. The [swift.org](https://www.swift.org/install/) toolchain also works.

```bash
cd Packages/TrainCore
swift test                                   # build + run all ~800 tests (well under a second after the first build)
swift test --filter PaceFormattingTests      # one suite
swift test --filter "PlanCalendarTests/shiftsAccumulate"   # one test
```

The first build takes a little longer while SwiftPM sets up `.build/`. After that, a change-and-retest loop takes a second or two.

**Editors.** Pick whichever you like:

- **Xcode:** *File → Open…* and choose `Packages/TrainCore/Package.swift` (not `Train.xcodeproj`). ⌘U runs the tests, and the diamond beside each `@Test` runs one.
- **VS Code or Cursor:** install the official *Swift* extension (swiftlang.swift-vscode). It runs `sourcekit-lsp` for completion and go-to-definition, and has a test explorer.
- **Anything else:** `sourcekit-lsp` ships with the toolchain, and `swift test` is all you need.

## 2. What lives here

```mermaid
flowchart LR
    subgraph Core["Packages/TrainCore"]
        Models["Models/<br/>@Model classes: Exercise · StrengthExercise · StrengthRecord · TrainingPlan …<br/>value types: Workout · ExerciseType · LiftMetric …<br/>TrainSchema"]
        Services["Services/<br/>Strength · Plans · Connections (CSV, import) · ExercisePlanner · ExerciseLibrary · HybridWeek"]
        Pres["Presentation/<br/>chart bucketing · week mileage · pagination · plan copy"]
        Ext["Extensions/<br/>Date+Week · Double+Distance · Double+Weight"]
        Res["Resources/<br/>plan presets · exercise library · movement groups (JSON)"]
    end
    App["Train app (SwiftUI)"] -->|"@_exported import TrainCore"| Core
    Tests["Tests/TrainCoreTests"] -->|"@testable import TrainCore"| Core
```

The folders mirror the app's (`Train/Extensions`, `Train/Models`, `Train/Services`), so code is where an app developer would look for it. Tests mirror the source folders.

**The dependency rule.** TrainCore imports only `Foundation`, `SwiftData` and `CoreGraphics`. Views, colours, HealthKit, networking and anything that needs a running app stay in `Train/`. If a type needs both, split it. For example, `ExerciseType` lives here, but its SwiftUI colour lives in the app's `ExerciseType+Style.swift`.

**Product rules you'll see in the code** (the full list is in the repo's `CLAUDE.md`):

- **One internal unit per quantity.** Distance is always stored in **miles**, weight in **pounds**, durations in **seconds**. Conversion to km/kg happens only for display (`toDisplayDistance(metric:)`, `LiftMetric.displayValue(fromStored:metric:)`).
- **`nil` means "not recorded", never zero.** An optional rating that is `nil` is left out of prompts and charted as a gap.
- **The athlete decides what is hard.** Nothing infers a hard workout from pace, distance or type.
- **Week start is a setting.** Helpers that take `firstWeekday:` follow it. The no-argument versions are Sunday-first and exist for month grids.

## 3. Swift for engineers from elsewhere

### Quick translation table

| Concept | Swift | TypeScript | Kotlin | Python |
|---|---|---|---|---|
| Constant / variable | `let x = 1` / `var x = 1` | `const` / `let` | `val` / `var` | — |
| Nullable | `Int?`, `nil` | `number \| undefined` | `Int?`, `null` | `Optional[int]`, `None` |
| Unwrap or default | `x ?? 0` | `x ?? 0` | `x ?: 0` | `x if x is not None else 0` |
| Safe call | `x?.count` | `x?.length` | `x?.length` | — |
| Value type | `struct` | — (objects are references) | `data class` (but a reference) | `@dataclass(frozen=True)` (but a reference) |
| Reference type | `final class` | `class` | `class` | `class` |
| Tagged union | `enum` with associated values | discriminated union | `sealed class` | — |
| Interface | `protocol` | `interface` | `interface` | `Protocol` |
| Add methods to an existing type | `extension` | — | extension functions | — |
| Exceptions | `throws` / `try` / `catch` | `throw` / `try` | `throw` / `try` | `raise` / `try` |
| Lambda | `{ x in x * 2 }` or `{ $0 * 2 }` | `x => x * 2` | `{ x -> x * 2 }` / `{ it * 2 }` | `lambda x: x * 2` |
| String interpolation | `"\(value) mi"` | `` `${value} mi` `` | `"$value mi"` | `f"{value} mi"` |

### `let`, `var`, and type inference

`let` can't be reassigned and `var` can. Prefer `let`. Types are inferred, so you write them only at API boundaries:

```swift
let value = metric ? self * milesToKm : self   // inferred Double
let unit = metric ? "km" : "mi"                  // inferred String
```

### `struct` vs `class`: value semantics

A `struct` is copied on assignment, like a number. Changing a copy never changes the original, so you don't have to think about aliasing. Most TrainCore types are structs or enums. `PlanCalendar` is a struct whose `shifted(...)` returns a **new** calendar rather than mutating the old one:

```swift
let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4).shifted(fromWeek: 2, byDays: 7)
```

A `class` is a shared reference, like an object in TypeScript. Classes are used where identity matters, such as `CoachLaunchRouter.shared` (one router the whole app talks to) and every SwiftData model. A `@Model final class Exercise` is a row in the database, and two variables holding it see the same row. `final class` means "can't be subclassed", which is the default you want.

### Optionals

`T?` is "a `T` or `nil`". The compiler won't let you use it as a `T` until you unwrap it:

```swift
guard let url = CoachLaunchRoute.url(for: entry) else { return }   // early exit if nil
if let entry = CoachLaunchRoute.entry(from: url) { /* entry is non-optional here */ }
let distance = plannedMiles ?? 0                                     // default
```

`guard … else { return }` is the idiomatic early return: it reads as "require this, or leave". Avoid force-unwrapping (`value!`) in production code; it crashes on `nil`. Tests sometimes use it for fixture dates they know are valid.

### Enums: raw values and associated values

An enum with a **raw value** is a closed set of named constants backed by a string or integer. That makes it serialisable for free:

```swift
public enum LiftMetric: String, Codable, CaseIterable, Identifiable, Sendable {
    case weight
    case reps
    case time
    case distance
}
```

`CaseIterable` gives you `LiftMetric.allCases`, `Codable` gives you JSON encoding, and `Identifiable` lets SwiftUI lists use it. These are **protocols** (interfaces) that the compiler can implement for you.

An enum with **associated values** is a tagged union. Each case carries its own data:

```swift
public enum PlanWeekPosition: Equatable {
    case before
    case week(Int)   // inside plan week n
    case gap
    case after
}
```

`switch` must handle every case, so adding one makes the compiler point at every place that needs updating:

```swift
switch calendar.position(of: date) {
case .before, .after: return nil
case .gap:            return nil
case .week(let n):    return n
}
```

### Protocols and extensions

An `extension` adds methods to a type you didn't write, including standard-library types. All of TrainCore's formatting is extensions on `Double`, `Int` and `Date`:

```swift
extension Double {
    public func formattedDistance(metric: Bool) -> String {
        let value = metric ? self * milesToKm : self
        let unit = metric ? "km" : "mi"
        return "\(value.formattedDistanceNumber) \(unit)"
    }
}

3.1.formattedDistance(metric: false)   // "3.1 mi"
```

An `enum` with no cases can't be instantiated, so it is the idiomatic **namespace** for a bag of pure functions. `SeriesGenerator` and `CoachLaunchRoute` work this way, and you call them as `SeriesGenerator.occurrences(for: spec)`.

### Closures and collection pipelines

Collections have the usual `map`, `filter`, `reduce`, `first(where:)` and friends. `$0` is the first closure argument. This is `PlanCalendar` summing every shift that applies to a week:

```swift
public func shiftDays(forWeek week: Int) -> Int {
    shifts.filter { $0.fromWeek <= week }.reduce(0) { $0 + $1.days }
}
```

A single-expression function body is its return value, so no `return` is needed.

### Errors

A function that can fail is marked `throws`, and you call it with `try`. `try?` turns a failure into `nil` when you don't care why it failed:

```swift
let data = try Data(contentsOf: url)                                // propagates the error
let shift = try? JSONDecoder().decode(PlanShift.self, from: data)   // nil on failure
```

### Access control and `@testable`

| Keyword | Visible to |
|---|---|
| `private` | the enclosing declaration (and its extensions in the same file) |
| *(nothing)* = `internal` | the same module, i.e. TrainCore only |
| `public` | everyone who imports TrainCore, including the app |

The app can only call what is `public`. A struct's automatic memberwise initializer is always `internal`, so a struct the app constructs needs an explicit `public init(...)` (see `PlanShift` and `ExerciseSeriesSpec`). Tests use `@testable import TrainCore`, which also exposes `internal` declarations, so a helper only tests touch can stay internal.

### `Date` and `Calendar` gotchas

- A `Date` is an instant, not a calendar day. Normalise with `.startOfDay` before comparing days.
- "Week" depends on the first weekday. Use `startOfWeek(firstWeekday:)` with the athlete's setting. The bare `startOfWeek` is Sunday-first.
- Adding days via `Calendar` (`PlanCalendar.adding(days:to:)`) handles daylight-saving changes. Adding `86_400` seconds doesn't.
- Tests build dates with `DateComponents` so they don't depend on the day they run.

## 4. Swift Testing in ten minutes

TrainCore uses **Swift Testing** (`import Testing`), not the older XCTest.

```swift
import Foundation
import Testing
@testable import TrainCore

// MARK: - Pace Formatting Tests

struct PaceFormattingTests {

    @Test func imperialSixMinuteMile() {
        // 5 miles in 30 min → 6:00 /mi
        #expect(1800.formattedPace(distanceMiles: 5.0, metric: false) == "6:00 /mi")
    }

    @Test func zeroDistanceReturnsDash() {
        #expect(1800.formattedPace(distanceMiles: 0.0, metric: false) == "--")
    }
}
```

- **A suite is a `struct`**, and each `@Test func` is a test. Suites get a fresh instance per test, so stored properties (like `PlanCalendarTests.monday`) are safe fixtures.
- **`#expect(condition)`** records a failure and keeps going. On failure it prints both sides of the comparison, so `#expect(a == b)` is all you need; there is no `assertEqual`.
- **`#require(optional)`** unwraps or stops the test. Use it instead of `!`, and mark the test `throws`:

  ```swift
  @Test func urlRoundTrips() throws {
      let url = try #require(CoachLaunchRoute.url(for: entry))
      #expect(CoachLaunchRoute.entry(from: url) == entry)
  }
  ```
- **An optional message** explains intent: `#expect(calendar.weekStart(1) == day(7), "earlier weeks stay")`.
- **Parameterized tests** run one body over many inputs, and each input is reported separately:

  ```swift
  @Test(arguments: LiftMetric.allCases)
  func everyMetricStepsUpward(metric: LiftMetric) {
      #expect(metric.stepIncrement(metric: false) > 0)
      #expect(metric.stepIncrement(metric: true) > 0)
  }
  ```

**Conventions in this repo:** one suite per type or topic, named `<Thing>Tests`, headed by a `// MARK: - <Thing> Tests` line, in `Tests/TrainCoreTests/<same folder as the source>/<Thing>Tests.swift`. Every public method gets at least one test, and edge cases (empty input, zero, boundaries) get their own.

## 5. Worked examples

Each example is a loop: read the code, read its test, break the code on purpose, watch the right test fail, then put it back. Use `git checkout -- <file>` to undo if you get lost.

### Example 1: pace formatting (a pure function)

**Read** `Sources/TrainCore/Extensions/Double+Distance.swift`, `Int.formattedPace(distanceMiles:metric:)`:

```swift
public func formattedPace(distanceMiles: Double, metric: Bool) -> String {
    guard distanceMiles > 0 else { return "--" }
    let distance = metric ? distanceMiles * milesToKm : distanceMiles
    guard distance > 0 else { return "--" }
    let secondsPerUnit = Double(self) / distance
    guard secondsPerUnit.isFinite else { return "--" }
    let totalSeconds = Int(secondsPerUnit)
    let minutes = totalSeconds / 60
    let seconds = totalSeconds % 60
    return String(format: "%d:%02d /%@", minutes, seconds, metric ? "km" : "mi")
}
```

Things to notice:

- It's an extension on `Int`. `self` is the duration in seconds, so you call it as `1800.formattedPace(...)`.
- Three `guard`s handle the cases a runner never sees but the app must survive: no distance (strength workouts), and a non-finite result.
- `Int(secondsPerUnit)` **truncates**. Watches do the same, so 6:05.9 reads as 6:05.
- The distance arrives in miles (the internal unit) and is converted only when `metric` is true.

**Read** `Tests/TrainCoreTests/Extensions/PaceFormattingTests.swift`. Each test names the behaviour it pins.

**Break it.** Change the truncation to rounding:

```swift
let totalSeconds = Int(secondsPerUnit.rounded())
```

Run `swift test --filter PaceFormattingTests`. `metricConvertsCorrectly` fails: 5 miles in 30 minutes is 223.69 s/km, which rounds to 3:44 instead of 3:43. The failure message shows both strings. Revert the change.

**Extend it.** Add a test for a pace slower than an hour per mile (`7200.formattedPace(distanceMiles: 1, metric: false)`). Decide what it *should* print, write the `#expect`, and run it.

### Example 2: plan calendar (date math with state)

**Read** `Sources/TrainCore/Services/Plans/PlanCalendar.swift`. An applied training plan has a start date and a number of weeks. When the athlete nudges the plan ("push everything from week 3 back a week"), a `PlanShift` is appended instead of rewriting dates:

```swift
public func shiftDays(forWeek week: Int) -> Int {
    shifts.filter { $0.fromWeek <= week }.reduce(0) { $0 + $1.days }
}

public func weekStart(_ week: Int) -> Date {
    Self.adding(days: 7 * week + shiftDays(forWeek: week), to: startDate)
}
```

A week's start is its original position plus every shift that applies to it. A nudge opens a **gap** in the calendar, which `position(of:)` reports as `.gap`.

**Read** `Tests/TrainCoreTests/Services/PlanCalendarTests.swift`. It fixes `monday` to 2026-11-30 and builds every other date as an offset (`day(14)`), so the expectations read like a calendar.

**Break it.** In `shiftDays(forWeek:)`, change `<=` to `<`, an off-by-one that would make a nudge skip its own first week. `swift test --filter PlanCalendarTests` now fails four tests. Start with `aNudgeMovesLaterWeeksAndOpensAGap`: week 2 should start on `day(21)` but now starts on `day(14)`, so the gap and the week positions after it are wrong too. One small bug breaking several tests at once is normal, so read the most specific failure first. Revert.

**Extend it.** Write a test showing that two nudges at the same week add up (`[PlanShift(fromWeek: 1, days: 7), PlanShift(fromWeek: 1, days: 7)]` moves week 1 by 14 days).

### Example 3: the strength week (SwiftData models)

Most of the app's rules take SwiftData models directly. Two facts make them easy to test:

1. **A `@Model` object works without a database.** `StrengthExercise(name: "Squat", …)` is an ordinary object until you `insert` it into a context. Rules that only *read* models, like most of `Services/Strength`, need no database at all in their tests.
2. **When a rule fetches or saves, give it an in-memory database.** `TrainSchema.makeInMemoryContainer()` returns a throwaway SwiftData container with nothing on disk and no iCloud sync.

**Read** `Sources/TrainCore/Services/Strength/StrengthWeek.swift`, `carryover(_:records:now:firstWeekday:)`. It builds Home's "Still to do this week" list: active cards from earlier days this week that have no record yet.

```swift
let today = now.startOfDay
let done = recordsBySlot(records, now: now, firstWeekday: firstWeekday)
var missed: [(slot: StrengthExercise, date: Date)] = []
for slot in slots where !slot.isOffloaded && done[slot.id] == nil {
    let laneDate = date(ofLane: slot.weekdayIndex, now: now, firstWeekday: firstWeekday)
    if laneDate < today { missed.append((slot, laneDate)) }
}
```

`for … where …` filters inside the loop header, and `missed` is an array of **tuples** (`(slot:, date:)`), Swift's lightweight unnamed records.

**Read** `Tests/TrainCoreTests/Services/Strength/StrengthWeekTests.swift`. Its helpers build cards and records as plain objects, with no context:

```swift
private func slot(_ name: String, lane: Int, order: Int = 0, offloaded: Bool = false) -> StrengthExercise {
    StrengthExercise(name: name, muscleGroup: .chest, weekdayIndex: lane, isOffloaded: offloaded, sortOrder: order)
}
```

**Break it.** Change `laneDate < today` to `laneDate <= today`. Today's own lane now counts as "still to do", and `carryoverListsUnrecordedActiveCardsFromEarlierDays` fails with *Deadlift* (Thursday's card) in the list. Revert.

**Now one that needs a database.** `StrengthLiftRegistry.findOrCreate(for:metric:in:)` looks a lift up and inserts it if it's missing, so its test gives it a real context:

```swift
@Test func findOrCreateIsIdempotentAndKeepsTheExistingMetric() throws {
    let context = ModelContext(TrainSchema.makeInMemoryContainer())
    let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank", muscleGroup: .core)
    context.insert(slot)
    let first = StrengthLiftRegistry.findOrCreate(for: slot, metric: .time, in: context)
    let second = StrengthLiftRegistry.findOrCreate(for: slot, metric: .reps, in: context)
    #expect(first === second)                                            // same object, not just equal
    #expect(try context.fetch(FetchDescriptor<StrengthLift>()).count == 1)
}
```

`===` compares identity (the same instance), which only makes sense for classes. Always create the context as `ModelContext(container)`, never `container.mainContext`: the main context is tied to the main thread, and Swift Testing runs tests in parallel.

**Extend it.** Write a `carryover` test for a card offloaded mid-week: it's on Monday's lane with no record, but `isOffloaded` is true, so it shouldn't appear.

## 6. Your first change

1. **Write the test first.** Add or extend a suite next to the code you're changing, and run it to see it fail.
2. **Make it pass** with the smallest change, then run the whole package: `swift test`.
3. **Document it.** Every public and internal function has a `///` doc comment (what it does, `- Parameter`, `- Returns`). Keep the style of the file you're in.
4. **Check the app still builds** if you changed a `public` signature. Someone with Xcode runs `xcodebuild -scheme Train -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build` from the repo root, or opens `Train.xcodeproj` and presses ⌘B. Behaviour the user sees is checked in the simulator before merging.
5. **Commit** with a [Conventional Commit](https://www.conventionalcommits.org/) message (`feat(plans): …`, `fix(core): …`, `test(core): …`), one logical step per commit.

## 7. Troubleshooting

| Symptom | Likely cause |
|---|---|
| App build: *"cannot find 'X' in scope"* or *"'X' is inaccessible due to 'internal' protection level"* | `X` in TrainCore isn't `public` yet, or it's a struct whose memberwise `init` the app calls. Add `public` or a `public init`. |
| `swift test`: *"cannot find type 'Color'"* / *"no such module 'UIKit'"* | UI code crept into TrainCore. Move the UI part to an extension in `Train/`. |
| A date test passes locally but fails elsewhere | The test depends on today's date or the machine's time zone. Build dates from fixed `DateComponents`. |
| First `swift test` is slow | SwiftPM is building `.build/` from scratch. Later runs are incremental. |
| Xcode shows stale errors after a move | *Product → Clean Build Folder* (⇧⌘K), or close and reopen `Package.swift`. |
