//
//  PlanGoalTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanGoal Tests

struct PlanGoalTests {

    /// The race fixture with a `goals` key spliced in (or none).
    private func race(goals: String?) throws -> PlanPreset {
        let json = PlanFixtures.raceJSON.replacingOccurrences(of: #""goals":["race"],"#, with: goals.map { #""goals":\#($0),"# } ?? "")
        return try PlanCatalog.decode(Data(json.utf8))
    }

    @Test func goalsDecodeAndDropUnknownValues() throws {
        #expect(try race(goals: #"["race","endurance"]"#).goals == [.race, .endurance])
        #expect(try race(goals: #"["race","juggling"]"#).goals == [.race], "an unknown goal from a newer file is dropped")
        #expect(try race(goals: nil).goals == nil)
    }

    @Test func goalsRoundTripThroughEncoding() throws {
        var preset = PlanFixtures.hybrid
        preset.goals = [.endurance, .strength]
        let decoded = try PlanCatalog.decode(JSONEncoder().encode(preset))
        #expect(decoded.goals == [.endurance, .strength])
    }

    @Test func validatorRequiresGoalsOnBundledPresetsOnly() throws {
        let missing = try race(goals: nil)
        #expect(PresetValidator.goalProblems(missing, mode: .bundled) == ["no goals"])
        #expect(PresetValidator.goalProblems(missing, mode: .custom).isEmpty)
        #expect(PresetValidator.goalProblems(try race(goals: "[]"), mode: .bundled) == ["no goals"])
    }

    @Test func raceGoalBelongsToRacePlansAlone() throws {
        #expect(PresetValidator.goalProblems(try race(goals: #"["race"]"#), mode: .bundled).isEmpty)
        #expect(PresetValidator.goalProblems(try race(goals: #"["endurance"]"#), mode: .custom) == ["a race plan needs the race goal"])
        var hybrid = PlanFixtures.hybrid
        hybrid.goals = [.race]
        #expect(PresetValidator.goalProblems(hybrid, mode: .custom) == ["only a race-anchored plan has the race goal"])
        hybrid.goals = [.strength, .strength]
        #expect(PresetValidator.goalProblems(hybrid, mode: .bundled) == ["a goal is listed twice"])
    }

    @Test func normalizedKeepsRaceInStepWithTheAnchor() {
        #expect(PlanGoal.normalized(nil, isEventPlan: false) == nil)
        #expect(PlanGoal.normalized(nil, isEventPlan: true) == [.race])
        #expect(PlanGoal.normalized([.race, .strength], isEventPlan: false) == [.strength])
        #expect(PlanGoal.normalized([.race], isEventPlan: false) == nil)
        #expect(PlanGoal.normalized([.muscle, .race, .muscle], isEventPlan: true) == [.race, .muscle])
    }

    @Test func customDraftDropsRaceWhenAPlanStopsBeingARacePlan() {
        var preset = PlanFixtures.race
        preset.goals = [.race, .endurance]
        var draft = CustomPlanDraft(preset: preset)
        draft.setRepeating(true)
        #expect(draft.makePreset().goals == [.endurance])
    }

    @Test func customDraftTogglesGoalsButNeverRace() {
        var draft = CustomPlanDraft.blank()
        #expect(draft.goals.isEmpty && draft.makePreset().goals == nil)
        draft.toggleGoal(.muscle)
        draft.toggleGoal(.strength)
        draft.toggleGoal(.race)
        #expect(draft.goals == [.muscle, .strength])
        #expect(draft.makePreset().goals == [.muscle, .strength])
        draft.toggleGoal(.muscle)
        #expect(draft.makePreset().goals == [.strength])
    }

    @Test func customDraftOfARacePlanKeepsRaceFirst() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)
        #expect(draft.goals.isEmpty, "race isn't a choosable goal")
        draft.toggleGoal(.endurance)
        #expect(draft.makePreset().goals == [.race, .endurance])
    }

    @Test func everyBundledPresetHasGoals() {
        for preset in PlanCatalog.bundled {
            #expect(!(preset.goals ?? []).isEmpty, "\(preset.id) has no goals")
            #expect((preset.goals ?? []).contains(.race) == preset.isEventPlan, "\(preset.id)")
        }
    }

    @Test func everyGoalHasCopy() {
        for goal in PlanGoal.allCases {
            #expect(!goal.displayName.isEmpty && !goal.heading.isEmpty && !goal.systemImage.isEmpty)
        }
        #expect(!PlanGoal.nonRace.contains(.race) && PlanGoal.nonRace.count == PlanGoal.allCases.count - 1)
    }
}
