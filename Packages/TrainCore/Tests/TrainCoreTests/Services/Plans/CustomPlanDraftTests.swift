//
//  CustomPlanDraftTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - CustomPlanDraft Tests

struct CustomPlanDraftTests {

    private let ids = (PlanFixtures.libraryIDs, PlanFixtures.groupIDs)

    @Test func aDraftOfAPresetRoundTripsUnchanged() {
        let draft = CustomPlanDraft(preset: PlanFixtures.race)
        #expect(draft.weekCount == 3 && !draft.isRepeating)
        #expect(draft.makePreset() == PlanFixtures.race)
        let hybrid = CustomPlanDraft(preset: PlanFixtures.hybrid)
        #expect(hybrid.isRepeating && hybrid.weekCount == 1)
        #expect(hybrid.makePreset() == PlanFixtures.hybrid)
    }

    @Test func blankDraftNeedsSomethingInIt() {
        var draft = CustomPlanDraft.blank()
        #expect(draft.problems(libraryIDs: ids.0, groupIDs: ids.1) == ["Add at least one session or lift."])
        draft.addItem(PresetStrengthItem(id: "", day: 0, lift: "back-squat", sets: 3, reps: 5))
        #expect(draft.problems(libraryIDs: ids.0, groupIDs: ids.1).isEmpty)
        let preset = draft.makePreset()
        #expect(preset.disciplines == [.strength] && preset.isSteady && preset.cardio == nil)
    }

    @Test func lengthChangesResizeWeeksAndResetPhases() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)
        draft.setLength(5)
        #expect(draft.weekCount == 5)
        var preset = draft.makePreset()
        #expect(preset.phases == [PlanPhase(name: .base, weeks: [1, 5])])
        #expect(preset.lightWeeks == [2])
        draft.setLength(1)
        #expect(draft.weekCount == 1)
        preset = draft.makePreset()
        #expect(preset.lightWeeks == [])
        draft.setLength(0)
        #expect(draft.isRepeating && draft.weekCount == 1)
        preset = draft.makePreset()
        #expect(preset.anchor == .start && preset.phases == [PlanPhase(name: .steady, weeks: [1, 1])])
        #expect(preset.event == nil, "a repeating plan is no longer race prep")
        draft.setLength(99)
        #expect(draft.lengthWeeks == CustomPlanDraft.maxWeeks)
    }

    @Test func repeatingPlansGrowTheirCycle() {
        var draft = CustomPlanDraft(preset: PlanFixtures.hybrid)
        draft.addCycleWeek()
        #expect(draft.weekCount == 2)
        var fixed = CustomPlanDraft(preset: PlanFixtures.race)
        fixed.addCycleWeek()
        #expect(fixed.weekCount == 3, "a fixed plan's weeks follow its length")
    }

    @Test func sessionsAreEditedInDayOrder() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)
        draft.addSession(PresetCardioSession(day: 0, type: "Easy Run", distance: 3), week: 1)
        #expect(draft.cardioWeeks[1].map(\.day) == [0, 1, 6])
        draft.updateSession(PresetCardioSession(day: 5, type: "Easy Run", distance: 3), week: 1, at: 0)
        #expect(draft.cardioWeeks[1].map(\.day) == [1, 5, 6])
        draft.removeSession(week: 1, at: 1)
        #expect(draft.cardioWeeks[1].map(\.day) == [1, 6])
        draft.copyWeek(0, to: 1)
        #expect(draft.cardioWeeks[1] == draft.cardioWeeks[0])
        draft.removeSession(week: 9, at: 0)  // out of range: no-op
        for week in 0..<draft.weekCount {
            while !draft.cardioWeeks[week].isEmpty { draft.removeSession(week: week, at: 0) }
        }
        #expect(draft.makePreset().cardio == nil && draft.makePreset().disciplines.isEmpty)
    }

    @Test func strengthItemsGetFreshIDs() {
        var draft = CustomPlanDraft(preset: PlanFixtures.hybrid)
        draft.addItem(PresetStrengthItem(id: "ignored", day: 3, lift: "pull-up", sets: 3, reps: 8))
        draft.addItem(PresetStrengthItem(id: "ignored", day: 3, name: "Farmer Carry", metric: .distance))
        #expect(Set(draft.strengthItems.map(\.id)).count == 5)
        #expect(draft.items(onDay: 3).count == 3)
        var item = draft.strengthItems.last!
        item.day = 4
        draft.updateItem(item)
        #expect(draft.items(onDay: 4).map(\.name) == ["Farmer Carry"])
        draft.removeItem(id: item.id)
        #expect(draft.items(onDay: 4).isEmpty)
        #expect(draft.makePreset().strength?.phaseRules == ["peak": .maintain], "phase rules are kept")
        #expect(draft.problems(libraryIDs: ids.0, groupIDs: ids.1).isEmpty)
    }
}
