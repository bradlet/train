//
//  PlanResetTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - What the athlete changed, and Reset to Plan Default (#51)

struct PlanResetTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }

    /// 4 weeks of a Sunday long run (5, 6, 7, 8 km, or a 10 km race) and a weekly-stepping squat.
    private func preset(race: Bool = false) -> PlanPreset {
        let last = race ? #"{"day":6,"type":"Race","distance":10,"key":true}"# : #"{"day":6,"type":"Long Run","distance":8}"#
        let json = """
        {"schemaVersion":1,"id":"fixture-four","version":1,"name":"Four","persona":"p","disciplines":["cardio","strength"],
         "level":"building","prerequisites":[],"tagline":"t","summary":"s","goodFit":[],"notFor":[],
         "anchor":"\(race ? "race" : "start")",\(race ? #""event":"10k","# : "")"lengthWeeks":4,"unit":"km",
         "phases":[{"name":"build","weeks":[1,3]},{"name":"taper","weeks":[4,4]}],
         "cardio":{"weeks":[
           {"week":1,"sessions":[{"day":6,"type":"Long Run","distance":5}]},
           {"week":2,"sessions":[{"day":6,"type":"Long Run","distance":6}]},
           {"week":3,"sessions":[{"day":6,"type":"Long Run","distance":7}]},
           {"week":4,"sessions":[\(last)]}]},
         "strength":{"base":[{"id":"sq","day":0,"lift":"back-squat","sets":3,"reps":5,"progression":{"kind":"stepEvery","weeks":1}}]}}
        """
        return try! PlanCatalog.decode(Data(json.utf8))
    }

    private func apply(race: Bool = false, _ context: ModelContext) throws -> TrainingPlan {
        let params = PlanParameters(startDate: PlanFixtures.monday, raceDate: race ? PlanFixtures.day(27) : nil, longRunWeekday: nil, firstWeekday: 2)
        return try PlanApplier.apply(preset(race: race), parameters: params, in: context, now: PlanFixtures.monday).plan
    }

    private func runs(_ context: ModelContext) throws -> [Exercise] {
        try context.fetch(FetchDescriptor<Exercise>()).filter { $0.planID != nil }.sorted { $0.date < $1.date }
    }

    private func km(_ miles: Double) -> Double { (miles * 1.609344 * 10).rounded() / 10 }

    /// A plan-wide edit, as a scoped cardio edit leaves it: every long run
    /// in the snapshot and on the calendar becomes 9 km.
    private func editRuns(_ plan: TrainingPlan, _ context: ModelContext) throws {
        var edited = try #require(plan.preset)
        for index in edited.cardio!.weeks.indices {
            for s in edited.cardio!.weeks[index].sessions.indices { edited.cardio!.weeks[index].sessions[s].distance = 9 }
        }
        plan.specData = try JSONEncoder().encode(edited)
        for run in try runs(context) where !run.isCompleted { run.distanceMiles = 9 / 1.609344 }
    }

    private func summary(_ plan: TrainingPlan, _ context: ModelContext, now: Date) throws -> [String] {
        PlanEdits.summary(plan: plan, sessions: try context.fetch(FetchDescriptor<Exercise>()),
                          cards: try context.fetch(FetchDescriptor<StrengthExercise>()),
                          overrides: try context.fetch(FetchDescriptor<PlanWeekOverride>()), now: now)
    }

    private func reset(_ plan: TrainingPlan, _ context: ModelContext, now: Date) throws -> Bool {
        PlanReset.apply(plan, sessions: try context.fetch(FetchDescriptor<Exercise>()),
                        cards: try context.fetch(FetchDescriptor<StrengthExercise>()),
                        overrides: try context.fetch(FetchDescriptor<PlanWeekOverride>()), in: context, now: now)
    }

    // MARK: Edits

    @Test func aFreshPlanIsNotEdited() throws {
        let context = context()
        let plan = try apply(context)
        #expect(plan.appliedSpecData != nil)
        #expect(try summary(plan, context, now: PlanFixtures.day(8)).isEmpty)
        #expect(try !reset(plan, context, now: PlanFixtures.day(8)), "nothing to reset")
    }

    @Test func anAdoptedCardsOwnSetsAreNotAnEdit() throws {
        let context = context()
        let own = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", muscleGroup: .quads, weekdayIndex: 1,
                                   plannedSets: 5, plannedReps: 5)
        context.insert(own)
        let plan = try apply(context)
        #expect(own.planID == plan.id, "the plan took the athlete's squat over")
        #expect(try summary(plan, context, now: PlanFixtures.day(8)).isEmpty)
    }

    @Test func aPlanWideCardioEditIsListed() throws {
        let context = context()
        let plan = try apply(context)
        try editRuns(plan, context)
        let lines = try summary(plan, context, now: PlanFixtures.day(8))
        #expect(lines == ["Upcoming runs go back to the plan\u{2019}s distances, times and days (3 sessions)."])
    }

    @Test func liftSetsOptionalAndUpcomingWeekEditsAreListed() throws {
        let context = context()
        let plan = try apply(context)
        let squat = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first)
        let planWeek = StrengthPlanWeek(planID: plan.id, preset: plan.preset!, week: 1, lengthWeeks: 4)
        PlanCardReplacer.replace(squat, with: .lift(MuscleBalance.bundledLibraryByID["front-squat"]!), plan: plan,
                                 planWeek: planWeek, board: [squat], useMetricUnits: false, in: context)
        squat.plannedSets = 4
        squat.isOptional = true
        context.insert(PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 0, sets: 2))
        context.insert(PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 2, sets: 2))

        let lines = try summary(plan, context, now: PlanFixtures.day(8))
        #expect(lines == [
            "\(squat.name) goes back to Back Squat.",
            "Back Squat goes back to 3 \u{00D7} 5.",
            "Back Squat is required again.",
            "One-week changes in 1 upcoming week are cleared.",
        ], "last week's change is history")
    }

    @Test func aPlanFromBeforeTheAppliedCopyIsNotEdited() throws {
        let context = context()
        let plan = try apply(context)
        plan.appliedSpecData = nil
        try editRuns(plan, context)
        #expect(try summary(plan, context, now: PlanFixtures.day(8)).isEmpty)
    }

    // MARK: Reset

    @Test func resettingLaysUpcomingRunsOutAgainAndKeepsRecordedOnes() throws {
        let context = context()
        let plan = try apply(context)
        try editRuns(plan, context)
        let recorded = try #require(try runs(context).first { $0.planWeekIndex == 2 })
        recorded.workout = Workout(durationSeconds: 3600, distanceMiles: recorded.distanceMiles)
        try runs(context).first { $0.planWeekIndex == 3 }?.date = PlanFixtures.day(26)   // one run moved

        #expect(try reset(plan, context, now: PlanFixtures.day(8)))
        let after = try runs(context)
        #expect(after.map { km($0.distanceMiles) } == [9, 6, 9, 8], "past and recorded runs stay; upcoming go back")
        #expect(after.map(\.date) == [6, 13, 20, 27].map(PlanFixtures.day), "a moved run goes back to its day too")
        #expect(plan.preset == plan.appliedPreset)
        #expect(try summary(plan, context, now: PlanFixtures.day(8)).isEmpty)
    }

    @Test func resettingKeepsARepeatedWeek() throws {
        let context = context()
        let plan = try apply(context)
        #expect(PlanRepeat.apply(.thisWeek, to: plan, now: PlanFixtures.day(8), in: context))
        try editRuns(plan, context)
        #expect(try reset(plan, context, now: PlanFixtures.day(8)))
        let after = try runs(context)
        #expect(after.map { km($0.distanceMiles) } == [9, 6, 6, 7, 8])
        #expect(after.map(\.date) == [6, 13, 20, 27, 34].map(PlanFixtures.day))
        #expect(after.first { $0.date == PlanFixtures.day(20) }?.planWeekIndex == nil, "the replay stays in the gap")
    }

    @Test func resettingARacePlanKeepsItsReplacedWeek() throws {
        let context = context()
        let plan = try apply(race: true, context)
        #expect(PlanRepeat.apply(.thisWeek, to: plan, now: PlanFixtures.monday, in: context))
        try editRuns(plan, context)
        #expect(try reset(plan, context, now: PlanFixtures.monday))
        let after = try runs(context)
        #expect(after.map { km($0.distanceMiles) } == [5, 5, 7, 10])
        #expect(after[1].planWeekIndex == 1 && after.last?.type == .race)
    }

    @Test func resettingPutsTheLiftSetsAndOptionalBackAndClearsUpcomingWeeks() throws {
        let context = context()
        let plan = try apply(context)
        let squat = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first)
        let planWeek = StrengthPlanWeek(planID: plan.id, preset: plan.preset!, week: 1, lengthWeeks: 4)
        PlanCardReplacer.replace(squat, with: .lift(MuscleBalance.bundledLibraryByID["front-squat"]!), plan: plan,
                                 planWeek: planWeek, board: [squat], useMetricUnits: false, in: context)
        squat.plannedSets = 4
        squat.isOptional = true
        let past = PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 0, sets: 2)
        context.insert(past)
        context.insert(PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 2, sets: 2))

        #expect(try reset(plan, context, now: PlanFixtures.day(8)))
        #expect(squat.libraryExerciseID == "back-squat" && squat.name == "Back Squat")
        #expect(squat.plannedSets == 3 && squat.plannedReps == 5 && !squat.isOptional)
        #expect(plan.preset?.strength?.base.first?.lift == "back-squat")
        let rows = try context.fetch(FetchDescriptor<PlanWeekOverride>())
        #expect(rows.map(\.weekIndex) == [0], "only upcoming weeks are cleared")
        #expect(try summary(plan, context, now: PlanFixtures.day(8)).isEmpty)
    }

    @Test func aSteadyPlansTopUpFollowsTheReset() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
                                         in: context, now: PlanFixtures.monday).plan
        var edited = try #require(plan.preset)
        edited.cardio!.weeks[0].sessions[1].distance = 10
        plan.specData = try JSONEncoder().encode(edited)
        #expect(try reset(plan, context, now: PlanFixtures.day(1)))
        _ = PlanApplier.topUp(plan, sessions: try context.fetch(FetchDescriptor<Exercise>()), in: context, now: PlanFixtures.day(21))
        let long = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.type == .longRun }
        #expect(!long.isEmpty && long.allSatisfy { abs($0.distanceMiles - 8) < 0.001 })
        let weeks = Set(try context.fetch(FetchDescriptor<Exercise>()).compactMap(\.planWeekIndex))
        #expect(weeks.count == weeks.max()! + 1, "no week lost or doubled")
    }
}

// MARK: - Override skip

@MainActor
struct PlanWeekOverrideSkipTests {
    /// A this-week sets × reps edit must not bring back a lift the phase rests.
    @Test func overrideNeverUnskips() {
        var preset = PlanFixtures.hybrid
        preset.lengthWeeks = 8
        preset.phases = [
            PlanPhase(name: .base, weeks: [1, 3]), PlanPhase(name: .build, weeks: [4, 6]),
            PlanPhase(name: .peak, weeks: [7, 7]), PlanPhase(name: .taper, weeks: [8, 8]),
        ]
        preset.strength?.phaseRules = ["taper": .off]
        let planID = UUID()
        let squat = StrengthExercise(name: "Back Squat", weekdayIndex: 1, plannedSets: 3, plannedReps: 5)
        squat.planID = planID
        squat.planItemID = "sq"
        let plain = StrengthPlanWeek(planID: planID, preset: preset, week: 7, lengthWeeks: 8)
        #expect(plain.prescription(for: squat, metric: .weight, useMetricUnits: false)?.skipped == true)
        let edited = StrengthPlanWeek(planID: planID, preset: preset, week: 7, lengthWeeks: 8,
                                      overrides: ["sq#7": PlanOverrideValues(sets: 2, reps: 5, skipped: false)])
        #expect(edited.prescription(for: squat, metric: .weight, useMetricUnits: false)?.skipped == true)
        #expect(edited.prescription(for: squat, metric: .weight, useMetricUnits: false)?.sets == 2)
    }
}
