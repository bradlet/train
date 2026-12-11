//
//  UITestFixtures.swift
//  Train
//
//  Deterministic exercise fixtures used by UI test targets.
//  Activated only when the app is launched with `-uiTestSeed`.
//

import Foundation
import SwiftData

/// Seeds a deterministic set of exercises into the shared model container so
/// UI tests can exercise pagination, calendar navigation, detail-sheet, and
/// aerobic training flows against a known data set.
enum UITestFixtures {

    /// Number of recorded fixture exercises. 25 across 10-per-page → 3 pages,
    /// enough to exercise pagination boundaries and last-page-clamp on delete.
    static let workoutCount = 25

    /// Number of strength exercises seeded into today's lane. Two is enough
    /// for the Home tab's "which lift?" picker to appear.
    static let todayStrengthCount = 2

    /// Name of the seeded favorite workout (Tempo Run, 4 mi, 32:00).
    static let favoriteName = "Test Favorite Run"

    /// Clears any existing exercises in the context and inserts fresh
    /// fixtures. The most recent recorded exercise is "Test Workout 1" (today)
    /// and the oldest is "Test Workout 25" (24 days ago); two additional
    /// planned-only exercises (no `workout`) seed the training calendar, and
    /// the strength board gets today's lane plus one other day.
    static func seed(into container: ModelContainer) {
        let context = container.mainContext

        // Sticky Progress scopes (#17) live in UserDefaults, which outlives
        // the in-memory store; every UI test starts unscoped.
        for key in ["cardioProgressScope", "strengthProgressScope", ProgressPills.storageKey] {
            UserDefaults.standard.removeObject(forKey: key)
        }

        // Wipe existing data so each UI test launch starts clean. This
        // is safe because seeding only runs under `-uiTestSeed`, which also
        // forces an in-memory preview container.
        if let existing = try? context.fetch(FetchDescriptor<Exercise>()) {
            for exercise in existing {
                context.delete(exercise)
            }
        }
        if let existing = try? context.fetch(FetchDescriptor<StrengthExercise>()) {
            for exercise in existing {
                context.delete(exercise)
            }
        }
        try? context.delete(model: StrengthLift.self)
        try? context.delete(model: StrengthRecord.self)

        let calendar = Calendar.current
        let baseDate = Date()

        // Seed recorded exercises (one per day backward from today). Each
        // carries a `workout` so it appears in the History tab. Two fixtures
        // record a distance different from plan so the training tab's
        // completed/planned split renders in the above- and below-plan states.
        for index in 0..<workoutCount {
            let number = index + 1
            guard let day = calendar.date(byAdding: .day, value: -index, to: baseDate) else { continue }
            let duration = 1800 + (index * 60)   // 30m, 31m, 32m, ...
            let miles = 3.0 + Double(index) * 0.1
            // index 1 → "Test Workout 2" (yesterday): above plan (gold).
            // index 2 → "Test Workout 3" (two days ago): below plan (yellow).
            let workoutMiles: Double = switch index {
            case 1: miles + 1.0
            case 2: miles - 1.0
            default: miles
            }
            // Every 4th workout is opted out of training progress so the
            // History list's dimmed "Not training" row and the calendar's
            // hollow dot are both exercised under UI test. Index 3 is
            // "Test Workout 4".
            let countsTowardTraining = index % 4 != 3
            let exercise = Exercise(
                name: "Test Workout \(number)",
                type: countsTowardTraining ? .run : .walk,
                durationSeconds: duration,
                distanceMiles: miles,
                notes: "Seeded fixture \(number)",
                date: day,
                countsTowardTraining: countsTowardTraining,
                workout: Workout(
                    durationSeconds: duration,
                    distanceMiles: workoutMiles,
                    notes: "Seeded fixture \(number)",
                    // Every 5th workout is left unrated so the History
                    // chart's null-gap rendering and the dials' "Not set"
                    // state are both exercised under UI test.
                    feeling: index % 5 == 4 ? nil : 1 + (index % 5),
                    perceivedExertion: index % 5 == 4 ? nil : 1 + (index % 10)
                )
            )
            context.insert(exercise)
        }

        // Seed planned-only exercises for aerobic training UI tests.
        // A weekly series created through the production bulk path (4 rows).
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: baseDate) ?? baseDate
        let seriesSpec = ExerciseSeriesSpec(
            name: "Test Series Run",
            type: .run,
            startDate: tomorrow,
            cadence: .weekly,
            endDate: calendar.date(byAdding: .weekOfYear, value: 3, to: tomorrow) ?? tomorrow,
            baseDistanceMiles: 3.0,
            baseDurationSeconds: 1800
        )
        ExercisePlanner.createSeries(seriesSpec, in: context)

        // A concrete exercise tomorrow
        let concreteExercise = Exercise(
            name: "Test Concrete Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 6.0,
            date: tomorrow,
            // Marked key, so tomorrow is a key day for run-aware placement
            // (#25) — the only key session in the seed.
            isKeyWorkout: true
        )
        context.insert(concreteExercise)

        seedStrength(into: context)
        seedFavorites(into: context)

        try? context.save()
    }

    /// Launch argument (with `-uiTestSeed`) that defaults a race plan's race
    /// day to `raceSoonWeeks` weeks out, so a plan page opens on a race too
    /// soon for the whole plan (joining mid-plan) without driving a date picker.
    static let raceSoonArgument = "-uiTestRaceSoon"

    /// Weeks from today to the default race day under `raceSoonArgument`.
    static let raceSoonWeeks = 6

    /// The default race day a plan page should open on in a UI test, or
    /// `nil` outside one.
    static var raceSoonDate: Date? {
        let arguments = CommandLine.arguments
        guard arguments.contains("-uiTestSeed"), arguments.contains(raceSoonArgument) else { return nil }
        return PlanCalendar.adding(days: 7 * raceSoonWeeks, to: Date())
    }

    /// Launch argument (with `-uiTestSeed`) that starts the Minimum
    /// Effective Dose strength plan this week, with its Trap Bar Deadlift
    /// card on today's lane, for plan-card UI tests (#33).
    static let strengthPlanArgument = "-uiTestStrengthPlan"

    /// Applies a strength plan running this week and puts one plan card on today.
    static func seedStrengthPlan(into container: ModelContainer) {
        let context = container.mainContext
        guard let preset = PlanCatalog.preset(id: "minimum-effective-dose") else { return }
        let firstWeekday = Calendar.current.firstWeekday
        let parameters = PlanParameters(startDate: Date(), raceDate: nil, longRunWeekday: nil, firstWeekday: firstWeekday)
        guard let outcome = try? PlanApplier.apply(preset, parameters: parameters, in: context) else { return }
        let planID = outcome.plan.id
        let cards = (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
        if let trapBar = cards.first(where: { $0.planItemID == "trapbar" }) {
            trapBar.weekdayIndex = Date().weekdayIndex
        }
        try? context.save()
    }

    /// Launch argument (with `-uiTestSeed`) that runs Aerobic Base from
    /// three weeks ago with every run so far done at plan, so the plan
    /// offers more miles (#49).
    static let steadyPlanAtPlanArgument = "-uiTestSteadyPlanAtPlan"

    /// Applies Aerobic Base starting three weeks back and records each of
    /// its runs before this week at its planned distance.
    static func seedSteadyPlanAtPlan(into container: ModelContainer) {
        let context = container.mainContext
        guard let preset = PlanCatalog.preset(id: "aerobic-base") else { return }
        let firstWeekday = AppConfiguration.defaultWeekStartDay
        let thisWeek = Date().startOfWeek(firstWeekday: firstWeekday)
        let start = PlanCalendar.adding(days: -21, to: thisWeek)
        let parameters = PlanParameters(startDate: start, raceDate: nil, longRunWeekday: nil, firstWeekday: firstWeekday)
        guard let outcome = try? PlanApplier.apply(preset, parameters: parameters, in: context, now: start) else { return }
        let planID = outcome.plan.id
        let sessions = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
        for session in sessions where session.date < thisWeek {
            session.workout = Workout(durationSeconds: Int(session.distanceMiles * 540), distanceMiles: session.distanceMiles)
        }
        try? context.save()
    }

    /// Launch argument (with `-uiTestSeed`) that applies a phased custom
    /// strength plan whose Build phase starts this week.
    static let phasedPlanArgument = "-uiTestPhasedPlan"

    /// Launch argument (with `-uiTestSeed`) that applies the same plan so
    /// it finished last week: What next? is on offer.
    static let finishedPhasedPlanArgument = "-uiTestFinishedPhasedPlan"

    /// Applies a two-phase custom plan that started last week (Base, then
    /// Build from this week): Goblet Squat runs throughout, Deadlift only
    /// in Build, both on today. Deadlift was parked when the plan started
    /// and now waits to be added.
    /// - Parameter weeksAgo: When the plan started (1: Build starts this
    ///   week; 5: the 4-week plan finished last week).
    static func seedPhasedPlan(into container: ModelContainer, weeksAgo: Int = 1) {
        let context = container.mainContext
        let lastWeek = PlanCalendar.adding(days: -7 * weeksAgo, to: Date())
        let preset = PlanPreset(
            schemaVersion: PlanPreset.currentSchemaVersion, id: PlanPreset.customIDPrefix + "phased-fixture",
            version: 1, name: "Phased Fixture", persona: "", disciplines: [.strength], level: .foundational,
            prerequisites: [], tagline: "", summary: "", goodFit: [], notFor: [],
            anchor: .start, lengthWeeks: 4,
            phases: [PlanPhase(name: .base, weeks: [1, 1]), PlanPhase(name: .build, weeks: [2, 4])],
            strength: PresetStrength(base: [
                PresetStrengthItem(id: "squat", day: 0, lift: "goblet-squat", sets: 3, reps: 10, name: "Goblet Squat"),
                PresetStrengthItem(id: "deadlift", day: 0, lift: "conventional-deadlift", sets: 3, reps: 5,
                                   name: "Conventional Deadlift", phases: [1]),
            ])
        )
        let parameters = PlanParameters(startDate: lastWeek, raceDate: nil, longRunWeekday: nil, firstWeekday: Calendar.current.firstWeekday)
        guard let outcome = try? PlanApplier.apply(preset, parameters: parameters, in: context, now: lastWeek) else { return }
        let planID = outcome.plan.id
        let cards = (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
        for card in cards { card.weekdayIndex = Date().weekdayIndex }
        try? context.save()
    }

    /// Launch argument (with `-uiTestSeed`) that adds long run history for
    /// the Progress charts' 1Y and All scales (#31).
    static let chartHistoryArgument = "-uiTestChartHistory"

    /// Adds about 20 months of older runs — weekly, with a five-week break
    /// and a run of unrated weeks — before the standard 25 days, so the long
    /// chart scales have data to bucket, gaps to break on and months to label.
    static func seedChartHistory(into container: ModelContainer) {
        let context = container.mainContext
        let calendar = Calendar.current
        let start = Date()
        for week in 4..<88 {
            // A five-week break around 8 months back.
            if (34..<39).contains(week) { continue }
            guard let day = calendar.date(byAdding: .day, value: -week * 7, to: start) else { continue }
            let miles = 12 + Double((week * 7) % 11)
            let rated = !(50..<54).contains(week)
            context.insert(Exercise(
                name: "History Run \(week)",
                type: .run,
                durationSeconds: Int(miles * 540),
                distanceMiles: miles,
                date: day,
                workout: Workout(
                    durationSeconds: Int(miles * 540),
                    distanceMiles: miles,
                    feeling: rated ? 2 + (week % 4) : nil
                )
            ))
        }
        seedStrengthHistory(into: context, from: start)
        try? context.save()
    }

    /// Launch argument (with `-uiTestSeed`) that adds lifts with sparse,
    /// non-weight history for the Strength → Progress chart states.
    static let sparseStrengthArgument = "-uiTestSparseStrength"

    /// A reps lift with two sessions (sets × reps), a time lift with one,
    /// and a lift logged only as done.
    static func seedSparseStrength(into container: ModelContainer) {
        let context = container.mainContext
        let day = { (days: Int) in Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date() }
        context.insert(StrengthLift(liftKey: "pull-up", name: "Pull-Up", libraryExerciseID: "pull-up", muscleGroup: .back, primaryMetric: .reps))
        context.insert(StrengthRecord(liftKey: "pull-up", date: day(10), value: 8, metric: .reps, measurement: .max, sets: 3))
        context.insert(StrengthRecord(liftKey: "pull-up", date: day(3), value: 10, metric: .reps, measurement: .max, sets: 3))
        context.insert(StrengthLift(liftKey: "plank", name: "Plank", libraryExerciseID: "plank", muscleGroup: .core, primaryMetric: .time))
        context.insert(StrengthRecord(liftKey: "plank", date: day(2), value: 95, metric: .time))
        context.insert(StrengthLift(liftKey: "dead-bug", name: "Dead Bug", libraryExerciseID: "dead-bug", muscleGroup: .core, primaryMetric: .reps))
        context.insert(StrengthRecord(liftKey: "dead-bug", date: day(5), metric: .reps))
        context.insert(StrengthRecord(liftKey: "dead-bug", date: day(1), metric: .reps))
        try? context.save()
    }

    /// Six months of Barbell Bench Press (Max and Average, a few sessions
    /// logged as done) and some Chest Press group members, for Strength →
    /// Progress screenshots (#16).
    private static func seedStrengthHistory(into context: ModelContext, from start: Date) {
        let calendar = Calendar.current
        let bench = StrengthLift(liftKey: "barbell-bench-press", name: "Barbell Bench Press", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest)
        bench.defaultMeasurement = .max
        context.insert(bench)
        context.insert(StrengthLift(liftKey: "dumbbell-bench-press", name: "Dumbbell Bench Press", libraryExerciseID: "dumbbell-bench-press", muscleGroup: .chest))
        context.insert(StrengthLift(liftKey: "back-squat", name: "Back Squat", libraryExerciseID: "back-squat", muscleGroup: .quads))
        for week in 1..<26 {
            guard let day = calendar.date(byAdding: .day, value: -week * 7, to: start) else { continue }
            let progress = Double(26 - week)
            let isDone = week % 9 == 0
            context.insert(StrengthRecord(liftKey: "barbell-bench-press", date: day,
                                          value: isDone ? nil : 155 + progress * 2.5 - Double(week % 3) * 5,
                                          metric: .weight, measurement: .max))
            if week % 2 == 0 {
                context.insert(StrengthRecord(liftKey: "barbell-bench-press", date: day.addingTimeInterval(3_600),
                                              value: 135 + progress * 2, metric: .weight, measurement: .average))
            }
            if week % 3 == 0 {
                context.insert(StrengthRecord(liftKey: "dumbbell-bench-press", date: day, value: 50 + progress, metric: .weight, measurement: .average))
            }
            context.insert(StrengthRecord(liftKey: "back-squat", date: day, value: 205 + progress * 3, metric: .weight, measurement: .average))
        }
    }

    /// Replaces any favorites with a single known one, so the Home chip and
    /// the in-sheet "Start from Favorite" menu have something to pick.
    private static func seedFavorites(into context: ModelContext) {
        if let existing = try? context.fetch(FetchDescriptor<FavoriteWorkout>()) {
            for favorite in existing {
                context.delete(favorite)
            }
        }
        context.insert(FavoriteWorkout(
            name: favoriteName,
            type: .tempoRun,
            distanceMiles: 4.0,
            durationSeconds: 32 * 60
        ))
    }

    /// Seeds the strength board: `todayStrengthCount` exercises in today's
    /// lane, one offloaded (so Home's exclusion of offloaded work is
    /// exercised), one on another day, and one in yesterday's lane with no
    /// record — Home's "Still to do this week" (#15) on any day but the week's
    /// first. The first lift has a lift row and one recorded session (last
    /// week, so it has no ✓), so cards render lift-owned history.
    private static func seedStrength(into context: ModelContext) {
        let today = Date().weekdayIndex
        let otherDay = (today + 1) % 7

        for index in 0..<todayStrengthCount {
            let exercise = StrengthExercise(
                name: "Test Lift \(index + 1)",
                muscleGroup: index == 0 ? .chest : .back,
                weekdayIndex: today,
                sortOrder: index,
                plannedSets: 3,
                plannedReps: 8 + index
            )
            context.insert(exercise)
            if index == 0 {
                let lift = StrengthLiftRegistry.findOrCreate(for: exercise, metric: .weight, in: context)
                context.insert(StrengthRecord(
                    liftKey: lift.liftKey,
                    slotID: exercise.id,
                    date: Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date(),
                    value: 135,
                    metric: .weight,
                    measurement: .max
                ))
            }
        }

        context.insert(StrengthExercise(
            name: "Test Offloaded Lift",
            muscleGroup: .quads,
            weekdayIndex: today,
            isOffloaded: true,
            sortOrder: 0
        ))

        context.insert(StrengthExercise(
            name: "Test Other Day Lift",
            muscleGroup: .shoulders,
            weekdayIndex: otherDay,
            sortOrder: 0
        ))

        // A movement-group card (#24) on tomorrow's lane, planning the
        // built-in Chest Press group.
        context.insert(StrengthExercise(
            name: "Chest Press",
            muscleGroup: .chest,
            weekdayIndex: otherDay,
            sortOrder: 1,
            groupID: "group-chest-press"
        ))

        context.insert(StrengthExercise(
            name: "Test Missed Lift",
            muscleGroup: .hamstrings,
            weekdayIndex: (today + 6) % 7,
            sortOrder: 0
        ))
    }
}
