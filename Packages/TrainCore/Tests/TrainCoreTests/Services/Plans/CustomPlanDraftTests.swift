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

    @Test func switchingBetweenRepeatingAndFixed() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)
        draft.setRepeating(true)
        #expect(draft.isRepeating && draft.weekCount == 3 && draft.lengthWeeks == 0, "the cycle keeps its weeks")
        var preset = draft.makePreset()
        #expect(preset.anchor == .start && preset.phases == [PlanPhase(name: .steady, weeks: [1, 1])])
        #expect(preset.event == nil, "a repeating plan is no longer race prep")
        #expect(preset.lightWeeks == nil)

        draft.setRepeating(false)
        #expect(draft.lengthWeeks == CustomPlanDraft.startingFixedWeeks)
        #expect(draft.makePreset().phases == [PlanPhase(name: .base, weeks: [1, 4])])

        var hybrid = CustomPlanDraft(preset: PlanFixtures.hybrid)
        hybrid.setRepeating(false)
        #expect(hybrid.weekCount == 4 && hybrid.cardioWeeks[0] == PlanFixtures.hybrid.cardio?.weeks[0].sessions)
        #expect(hybrid.problems(libraryIDs: ids.0, groupIDs: ids.1).isEmpty)
    }

    @Test func repeatingPlansGrowAndShrinkTheirCycle() {
        var draft = CustomPlanDraft(preset: PlanFixtures.hybrid)
        draft.addCycleWeek()
        #expect(draft.weekCount == 2)
        draft.removeCycleWeek()
        draft.removeCycleWeek()
        #expect(draft.weekCount == 1, "never below one week")
        var fixed = CustomPlanDraft(preset: PlanFixtures.race)
        fixed.addCycleWeek()
        fixed.removeCycleWeek()
        #expect(fixed.weekCount == 3, "a fixed plan's weeks follow its phases")
    }

    @Test func theLengthIsTheSumOfThePhases() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)  // build 1–2, taper 3
        draft.addPhase(.race)
        #expect(draft.lengthWeeks == 5 && draft.weeks(ofPhase: 2) == 2)
        #expect(draft.phases.map(\.weeks) == [[1, 2], [3, 3], [4, 5]])
        draft.setWeeks(4, ofPhase: 0)
        #expect(draft.phases.map(\.weeks) == [[1, 4], [5, 5], [6, 7]])
        draft.setPhaseKind(.base, at: 0)
        #expect(draft.phases[0].name == .base)
        draft.setWeeks(0, ofPhase: 1)
        #expect(draft.weeks(ofPhase: 1) == 1, "at least a week")
        draft.setWeeks(99, ofPhase: 0)
        #expect(draft.lengthWeeks == CustomPlanDraft.maxWeeks, "capped")
        #expect(draft.phaseIndex(forWeek: 0) == 0 && draft.phaseIndex(forWeek: draft.lengthWeeks - 1) == 2)
        #expect(PresetValidator.phasesCover(draft.makePreset().phases, lengthWeeks: draft.lengthWeeks))
    }

    @Test func resizingAPhaseKeepsLaterWeeksSessionsAndLightWeeks() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)  // light week 2; race in week 3
        let raceWeek = draft.cardioWeeks[2]
        draft.setWeeks(4, ofPhase: 0)
        #expect(draft.weekCount == 5 && draft.cardioWeeks[4] == raceWeek, "taper moved, not trimmed")
        #expect(draft.cardioWeeks[2].isEmpty && draft.cardioWeeks[3].isEmpty, "new build weeks start empty")
        #expect(draft.lightWeeks == [2])
        draft.setWeeks(1, ofPhase: 0)
        #expect(draft.weekCount == 2 && draft.cardioWeeks[1] == raceWeek)
        #expect(draft.lightWeeks.isEmpty, "week 2 was in the trimmed part of build")
    }

    @Test func removingAPhaseRemovesItsWeeks() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)
        let raceWeek = draft.cardioWeeks[2]
        draft.removePhase(at: 0)
        #expect(draft.phases == [PlanPhase(name: .taper, weeks: [1, 1])])
        #expect(draft.cardioWeeks == [raceWeek] && draft.lightWeeks.isEmpty)
        draft.removePhase(at: 0)
        #expect(draft.phases.count == 1, "never the only phase")
    }

    @Test func lightWeeksToggleInsideThePlan() {
        var draft = CustomPlanDraft(preset: PlanFixtures.race)
        draft.toggleLightWeek(3)
        draft.toggleLightWeek(2)
        draft.toggleLightWeek(9)
        #expect(draft.lightWeeks == [3])
        #expect(draft.makePreset().lightWeeks == [3])
        var steady = CustomPlanDraft(preset: PlanFixtures.hybrid)
        steady.toggleLightWeek(1)
        #expect(steady.lightWeeks.isEmpty, "a repeating plan has no light weeks")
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

    // MARK: Strength by phase

    @Test func aPhasedDraftRoundTrips() {
        let draft = CustomPlanDraft(preset: PlanFixtures.phased)
        #expect(draft.makePreset() == PlanFixtures.phased)
        #expect(draft.problems(libraryIDs: ids.0, groupIDs: ids.1).isEmpty)
    }

    @Test func setRunsScopesALiftAndCollapsesToEveryPhase() {
        var draft = CustomPlanDraft(preset: PlanFixtures.phased)
        draft.setRuns(false, itemID: "sq", inPhase: 1)
        let squat = draft.strengthItems.first { $0.id == "sq" }!
        #expect(squat.phases == [0] && squat.phaseChanges == nil, "switching off drops its change there")
        draft.setRuns(false, itemID: "sq", inPhase: 0)
        #expect(draft.strengthItems.first { $0.id == "sq" }!.phases == [0], "a lift keeps at least one phase")
        draft.setRuns(true, itemID: "dl", inPhase: 0)
        #expect(draft.strengthItems.first { $0.id == "dl" }!.phases == nil, "every phase again")
        var steady = CustomPlanDraft(preset: PlanFixtures.hybrid)
        steady.setRuns(false, itemID: "sq", inPhase: 0)
        #expect(steady.strengthItems.first { $0.id == "sq" }!.phases == nil, "a repeating plan has no phases")
    }

    @Test func setChangeDropsAChangeEqualToTheBase() {
        var draft = CustomPlanDraft(preset: PlanFixtures.phased)
        draft.setChange(sets: 4, reps: 6, itemID: "press", inPhase: 1)
        let press = draft.strengthItems.first { $0.id == "press" }!
        #expect(press.phaseChanges == [PresetPhaseChange(phase: 1, sets: 4, reps: 6)])
        #expect(draft.plan(of: press, inPhase: 1) == (4, 6) && draft.plan(of: press, inPhase: 0) == (3, 8))
        draft.setChange(sets: 3, reps: 8, itemID: "press", inPhase: 1)
        #expect(draft.strengthItems.first { $0.id == "press" }!.phaseChanges == nil, "same as the base")
        draft.setChange(sets: nil, reps: nil, itemID: "sq", inPhase: 1)
        #expect(draft.strengthItems.first { $0.id == "sq" }!.phaseChanges == nil, "cleared")
    }

    @Test func addingALiftForOnePhase() {
        var draft = CustomPlanDraft(preset: PlanFixtures.phased)
        let id = draft.addItem(PresetStrengthItem(id: "", day: 4, lift: "pull-up", sets: 3, reps: 8, phases: [0, 1]), onlyInPhase: 1)
        #expect(draft.strengthItems.first { $0.id == id }!.phases == [1])
        let everywhere = draft.addItem(PresetStrengthItem(id: "", day: 4, lift: "push-up", sets: 3, reps: 8))
        #expect(draft.strengthItems.first { $0.id == everywhere }!.phases == nil)
        var steady = CustomPlanDraft(preset: PlanFixtures.hybrid)
        let plain = steady.addItem(PresetStrengthItem(id: "", day: 4, lift: "pull-up", sets: 3, reps: 8), onlyInPhase: 0)
        #expect(steady.strengthItems.first { $0.id == plain }!.phases == nil)
    }

    @Test func phaseEditsKeepLiftsInStep() {
        var draft = CustomPlanDraft(preset: PlanFixtures.phased)  // base, build; dl only in build
        draft.addPhase(.peak)
        #expect(draft.strengthItems.first { $0.id == "dl" }!.phases == [1, 2], "a new phase continues the last")
        draft.removePhase(at: 0)
        let squat = draft.strengthItems.first { $0.id == "sq" }!
        #expect(squat.phaseChanges == [PresetPhaseChange(phase: 0, sets: 5, reps: 5)], "re-indexed")
        #expect(draft.strengthItems.first { $0.id == "dl" }!.phases == nil, "now runs in every remaining phase")
        draft.setRuns(false, itemID: "press", inPhase: 0)
        draft.removePhase(at: 1)
        #expect(!draft.strengthItems.contains { $0.id == "press" }, "a lift that ran only in a removed phase goes with it")
        #expect(draft.problems(libraryIDs: ids.0, groupIDs: ids.1).isEmpty)
    }

    @Test func repeatingClearsPhaseChanges() {
        var draft = CustomPlanDraft(preset: PlanFixtures.phased)
        draft.setRepeating(true)
        #expect(draft.strengthItems.allSatisfy { $0.phases == nil && $0.phaseChanges == nil })
        #expect(!draft.makePreset().hasPhaseChanges)
    }

    @Test func phaseNotesDescribeTheEveryPhaseView() {
        var draft = CustomPlanDraft(preset: PlanFixtures.phased)
        let items = Dictionary(uniqueKeysWithValues: draft.strengthItems.map { ($0.id, $0) })
        #expect(draft.phaseNotes(for: items["sq"]!) == ["Build 5×5"])
        #expect(draft.phaseNotes(for: items["dl"]!) == ["Build only"])
        #expect(draft.phaseNotes(for: items["press"]!).isEmpty)
        draft.addPhase(.build)
        #expect(draft.phaseLabel(1) == "Build 1" && draft.phaseLabel(2) == "Build 2" && draft.phaseLabel(0) == "Base")
        #expect(draft.phaseLabel(9) == nil)
    }
}
