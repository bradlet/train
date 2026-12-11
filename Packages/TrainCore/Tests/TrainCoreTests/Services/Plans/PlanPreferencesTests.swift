//
//  PlanPreferencesTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Plan-suggested preferences (#46)

struct PlanPreferencesTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }
    private let suggestions = PlanPreferences(training: ["Walk": true, "Run": true], keyWorkouts: ["Tempo Run": true],
                                              weekStartDay: 1, liftTraining: ["plank": false, "back-squat": true])

    private func diff(_ preferences: PlanPreferences?, excluded: Set<ExerciseType> = TrainingInclusion.defaultExcluded,
                      keyTypes: Set<ExerciseType> = [], weekStartDay: Int = 2, lifts: [StrengthLift] = []) -> [PlanPreferenceChange] {
        PlanPreferenceDiff.changes(preferences, excluded: excluded, keyTypes: keyTypes, weekStartDay: weekStartDay,
                                   lifts: lifts, liftName: { $0 == "plank" ? "Plank" : $0 })
    }

    @Test func onlyDifferencesAreListed() {
        let changes = diff(suggestions)
        #expect(changes.map(\.title) == ["Walk counts toward training", "Tempo Run is a key workout", "Week starts on", "Plank counts toward training"],
                "Run already counts and a lift without history already counts")
        #expect(changes[0].current == "No" && changes[0].suggested == "Yes")
        #expect(changes[2].current == "Monday" && changes[2].suggested == "Sunday")
    }

    @Test func nothingDiffersMeansNoChanges() {
        #expect(diff(nil).isEmpty)
        #expect(diff(PlanPreferences(training: ["Walk": true]), excluded: [.hike]).isEmpty)
        #expect(diff(PlanPreferences(weekStartDay: 2)).isEmpty)
        let plank = StrengthLift(liftKey: "plank", name: "Plank", muscleGroup: .core)
        plank.countsTowardTraining = false
        #expect(diff(PlanPreferences(liftTraining: ["plank": false]), lifts: [plank]).isEmpty)
    }

    @Test func applyingChangesTheSettingsAndThePlansWalksCount() throws {
        let context = context()
        let preset = try #require(PlanCatalog.bundled.first { $0.id == "postpartum-return-1" })
        let changes = PlanPreferenceDiff.changes(preset.preferences, in: context, liftName: { $0 })
        #expect(changes.map(\.title) == ["Walk counts toward training"])

        PlanPreferenceDiff.applySettings(changes, in: context)
        _ = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
                                  in: context, now: PlanFixtures.monday)
        let walks = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.type == .walk }
        #expect(!walks.isEmpty && walks.allSatisfy(\.countsTowardTraining))
        #expect(!AppConfiguration.current(in: context).trainingExcludedTypes.contains(.walk))
        #expect(PlanPreferenceDiff.changes(preset.preferences, in: context, liftName: { $0 }).isEmpty, "nothing left to suggest")
    }

    @Test func skippingLeavesSettingsAndWalksAsTheyWere() throws {
        let context = context()
        let preset = try #require(PlanCatalog.bundled.first { $0.id == "postpartum-return-1" })
        _ = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
                                  in: context, now: PlanFixtures.monday)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).filter { $0.type == .walk }.allSatisfy { !$0.countsTowardTraining })
    }

    @Test func keyWeekStartAndLiftChangesApply() throws {
        let context = context()
        let plank = StrengthLift(liftKey: "plank", name: "Plank", muscleGroup: .core)
        context.insert(plank)
        let changes = PlanPreferenceDiff.changes(suggestions, in: context, liftName: { $0 })
        PlanPreferenceDiff.applySettings(changes, in: context)
        let config = AppConfiguration.current(in: context)
        #expect(config.keyWorkoutTypes == [.tempoRun] && config.weekStartDay == 1)
        #expect(plank.countsTowardTraining, "lifts wait until the plan's lifts exist")
        PlanPreferenceDiff.applyLifts(changes, in: context)
        #expect(!plank.countsTowardTraining)
        #expect(PlanPreferenceDiff.weekStart(in: changes) == 1)
    }

    @Test func theFieldRoundTripsAndIsValidated() throws {
        var preset = PlanFixtures.hybrid
        preset.preferences = suggestions
        #expect(try PlanCatalog.decode(try JSONEncoder().encode(preset)).preferences == suggestions)
        #expect(PlanFixtures.hybrid.preferences == nil)

        preset.preferences = PlanPreferences(training: ["Skate": true], weekStartDay: 9, liftTraining: ["not-a-lift": true])
        let problems = PresetValidator.problems(preset, libraryIDs: ["back-squat"], groupIDs: ["group-row"])
        #expect(problems.contains("preferences: unknown type Skate"))
        #expect(problems.contains("preferences: week start 9 not 1–7"))
        #expect(problems.contains("preferences: unknown lift not-a-lift"))
    }
}
