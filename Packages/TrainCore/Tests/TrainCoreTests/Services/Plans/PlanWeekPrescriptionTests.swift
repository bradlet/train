//
//  PlanWeekPrescriptionTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanWeekPrescription Tests

struct PlanWeekPrescriptionTests {

    /// 8 weeks: base 1–3, build 4–6, peak 7, taper 8; light week 4.
    private var program: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.lengthWeeks = 8
        preset.anchor = .start
        preset.phases = [
            PlanPhase(name: .base, weeks: [1, 3]), PlanPhase(name: .build, weeks: [4, 6]),
            PlanPhase(name: .peak, weeks: [7, 7]), PlanPhase(name: .taper, weeks: [8, 8]),
        ]
        preset.lightWeeks = [4]
        preset.strength?.phaseRules = ["peak": .maintain, "taper": .lightOnce]
        preset.cardio?.weeks = (1...8).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4)]) }
        return preset
    }

    private func item(_ id: String, in preset: PlanPreset) -> PresetStrengthItem { preset.strength!.base.first { $0.id == id }! }

    private func rx(_ id: String, week: Int, base: Double? = 200, preset: PlanPreset? = nil, override: PlanOverrideValues? = nil) -> PlanPrescription {
        let preset = preset ?? program
        let item = item(id, in: preset)
        return StrengthPlanWeek.prescription(item: item, preset: preset, week: week, base: base, sets: item.sets, reps: item.reps,
                                             step: 10, metric: .weight, useMetricUnits: false, override: override)
    }

    @Test func progressionCountsOnlyFullNonLightWeeks() {
        #expect(StrengthPlanWeek.progressedWeeks(before: 0, in: program) == 0)
        #expect(StrengthPlanWeek.progressedWeeks(before: 3, in: program) == 3)
        #expect(StrengthPlanWeek.progressedWeeks(before: 5, in: program) == 4, "light week 4 doesn't count")
        #expect(StrengthPlanWeek.progressedWeeks(before: 7, in: program) == 5, "peak (maintain) doesn't count")
    }

    @Test func stepEveryClimbsAndFreezesAtPeak() {
        #expect(rx("sq", week: 0).target == 200)
        #expect(rx("sq", week: 2).target == 220)
        let peak = rx("sq", week: 6)
        #expect(peak.target == 250 && peak.sets == 2, "maintenance: one fewer set, no new progression")
        #expect(rx("sq", week: 1, base: nil).target == nil, "trend-only lifts stay trend-only")
    }

    @Test func lightWeeksDropOneSetAndKeepTheTarget() {
        let light = rx("sq", week: 3)
        #expect(light.isLight)
        #expect(light.target == 230, "base 200 + 3 steps, unchanged by the light week")
        #expect(light.sets == 2 && light.setsCut == 1, "3 sets → 2")
        #expect(light.summary == "2×5 · −1 set")
        #expect(light.lightNote == "Your plan's light week: 2 sets instead of 3, same target.")
        #expect(rx("sq", week: 2).lightNote == nil)
        #expect(PlanPrescription(sets: nil, isLight: true, skipped: false).lightNote == "Your plan's light week: same target, keep it easy.")
        #expect(rx("sq", week: 2).setsCut == 0 && rx("sq", week: 2).summary == "3×5", "a full week cuts nothing")
    }

    @Test func lightWeeksNeverGoBelowOneSet() {
        let one = StrengthPlanWeek.prescription(item: item("sq", in: program), preset: program, week: 3, base: 200, sets: 1, reps: 5,
                                                step: 10, metric: .weight, useMetricUnits: false, override: nil)
        #expect(one.sets == 1 && one.setsCut == 0 && one.summary == "1×5")
        var preset = program
        preset.lightWeeks = [7]
        let peakLight = rx("sq", week: 6, preset: preset)
        #expect(peakLight.isLight && peakLight.sets == 1 && peakLight.setsCut == 1, "maintain cuts 3 → 2, the light week 2 → 1")
    }

    @Test func overridesBeatTheLightCut() {
        let kept = rx("sq", week: 3, override: PlanOverrideValues(sets: 3, reps: nil, target: nil, skipped: false))
        #expect(kept.sets == 3 && kept.setsCut == 0 && kept.summary == "3×5")
    }

    @Test func taperKeepsOneLightDay() {
        let first = rx("sq", week: 7)
        #expect(first.isLight && !first.skipped)
        #expect(first.sets == 2 && first.target == 250, "the light day cuts a set, not the weight")
        #expect(rx("rdl", week: 7).skipped, "only the first strength day remains")
    }

    @Test func wavesRaiseRepsThenWeight() {
        var preset = program
        preset.strength!.base[0].progression = ProgressionRule(kind: .wave, weeks: nil, steps: 3)
        #expect(rx("sq", week: 0, preset: preset).reps == 5)
        #expect(rx("sq", week: 1, preset: preset).reps == 6)
        #expect(rx("sq", week: 2, preset: preset).reps == 7)
        let next = rx("sq", week: 4, preset: preset) // progressed 3 (week 3 is light)
        #expect(next.reps == 5 && next.target == 210)
    }

    @Test func progressionOffsetMatchesThePrescription() {
        var preset = program
        #expect(StrengthPlanWeek.progressionOffset(item: item("row", in: preset), preset: preset, week: 5, step: 10) == 0, "hold")
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 2, step: 10) == 20)
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 6, step: 10) == 50,
                "light week 4 and the maintain peak earn nothing")
        for week in 0..<8 {
            #expect(rx("sq", week: week, base: 0).target == StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: week, step: 10))
        }
        preset.strength!.base[0].progression = ProgressionRule(kind: .wave, weeks: nil, steps: 3)
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 4, step: 10) == 10)
        preset.lengthWeeks = 0
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 4, step: 10) == 0, "steady plans don't progress")
    }

    @Test func primerOnlyAndOffRules() {
        var preset = program
        preset.strength?.phaseRules = ["taper": .primerOnly, "peak": .off]
        #expect(rx("rdl", week: 7, preset: preset).isLight)
        #expect(rx("sq", week: 7, preset: preset).skipped)
        #expect(rx("sq", week: 6, preset: preset).skipped)
    }

    @Test func overridesWinFieldByField() {
        let changed = rx("sq", week: 1, override: PlanOverrideValues(sets: 5, reps: nil, target: 195, skipped: false))
        #expect(changed.sets == 5 && changed.reps == 5 && changed.target == 195)
        #expect(rx("sq", week: 1, override: PlanOverrideValues(skipped: true)).skipped)
    }

    @Test func steadyPlansNeverProgressOnTheirOwn() {
        let steady = rx("sq", week: 10, preset: PlanFixtures.hybrid)
        #expect(steady.target == 200 && steady.sets == 3 && !steady.isLight)
    }

    @Test func weekContextOwnsPlanCardsHeadlinesAndStamps() {
        let planID = UUID()
        let week = StrengthPlanWeek(planID: planID, preset: program, week: 2, lengthWeeks: 8, overrides: ["sq#2": PlanOverrideValues(reps: 3, skipped: false)])
        #expect(week.headline == "Week 3 of 8 · Base")
        #expect(week.isProgram && !week.isLightWeek)
        #expect(StrengthPlanWeek(planID: planID, preset: program, week: 3, lengthWeeks: 8).isLightWeek)
        let card = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", plannedSets: 3, plannedReps: 5)
        #expect(week.prescription(for: card, metric: .weight, useMetricUnits: false) == nil, "not a plan card")
        #expect(card.weekSummary(week) == "3×5")
        card.planID = planID
        card.planItemID = "sq"
        card.targetValue = 200
        let planned = week.prescription(for: card, metric: .weight, useMetricUnits: false)
        #expect(planned?.reps == 3 && planned?.target == 220, "lower body steps 10 lb")
        #expect(card.weekSummary(week) == "3×3")
        #expect(card.weekSummary(week, metric: .reps) == "3×3")
        #expect(card.weekSummary(week, metric: .time) == nil, "a time lift plans a target, not sets × reps")
        let record = StrengthRecord(liftKey: "back-squat")
        week.stamp(record, slot: card)
        #expect(record.planID == planID && record.planWeekIndex == 2)
        let other = StrengthRecord(liftKey: "x")
        week.stamp(other, slot: StrengthExercise(name: "Curl"))
        #expect(other.planID == nil)
    }

    @Test func weekSummaryHidesSetsAndRepsForTimeAndDistanceLifts() {
        let card = StrengthExercise(name: "Plank", libraryExerciseID: "plank", plannedSets: 3, plannedReps: 8)
        #expect(card.weekSummary(nil) == "3×8")
        #expect(card.weekSummary(nil, metric: .reps) == "3×8")
        #expect(card.weekSummary(nil, metric: .time) == nil)
        #expect(card.weekSummary(nil, metric: .distance) == nil)
        let planID = UUID()
        let week = StrengthPlanWeek(planID: planID, preset: program, week: 2, lengthWeeks: 8, overrides: ["sq#2": PlanOverrideValues(skipped: true)])
        card.planID = planID
        card.planItemID = "sq"
        #expect(card.weekSummary(week, metric: .time) == "Off this week", "a rest week still shows")
    }

    @Test func weekTargetsAndCardTargetsFollowTheProgram() {
        let planID = UUID()
        let week = StrengthPlanWeek(planID: planID, preset: program, week: 2, lengthWeeks: 8)
        let card = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", plannedSets: 3, plannedReps: 5)
        card.planID = planID
        card.planItemID = "sq"
        card.targetValue = 200
        #expect(StrengthTargets.weekTarget(for: card, metric: .weight, useMetricUnits: false, planWeek: week) == 220)
        #expect(StrengthTargets.weekTarget(for: card, metric: .weight, useMetricUnits: false) == 200, "without the plan: the base")
        let shown = StrengthTargets.cardTarget(card, lift: nil, records: [], changes: [], lowerBody: true, useMetricUnits: false, now: Date(), planWeek: week)
        #expect(shown?.value == 220 && shown?.nudge == nil && shown?.isLight == false)
        let lightWeek = StrengthPlanWeek(planID: planID, preset: program, week: 3, lengthWeeks: 8)
        let light = StrengthTargets.cardTarget(card, lift: nil, records: [], changes: [], lowerBody: true, useMetricUnits: false, now: Date(), planWeek: lightWeek)
        #expect(light?.isLight == true && light?.value == 230, "a plan light week flags the card and keeps its target")
        #expect(card.weekSummary(lightWeek) == "2×5 · −1 set")
        #expect(card.isLight(in: lightWeek) && !card.isLight(in: week) && !card.isLight(in: nil))
        #expect(!StrengthExercise(name: "Curl").isLight(in: lightWeek), "the athlete's own cards aren't the plan's")
    }

    @Test func applySeedsTargetsFromTheAthletesRecords() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-3), value: 185, metric: .weight, measurement: .average))
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday)
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>()).filter { $0.planID == outcome.plan.id }
        #expect(cards.first { $0.planItemID == "sq" }?.targetValue == 185)
        #expect(cards.first { $0.planItemID == "rdl" }?.targetValue == nil, "no history, no invented weight")
        #expect(try context.fetch(FetchDescriptor<StrengthTargetChange>()).count == 1, "logged through the editor")
    }

    // MARK: Phase-scoped lifts (custom plans)

    private func phased(_ id: String, week: Int, sets: Int? = nil) -> PlanPrescription {
        let preset = PlanFixtures.phased
        let item = item(id, in: preset)
        return StrengthPlanWeek.prescription(item: item, preset: preset, week: week, base: 200, sets: sets ?? item.sets, reps: item.reps,
                                             step: 10, metric: .weight, useMetricUnits: false, override: nil)
    }

    @Test func aPhaseChangeReplacesSetsAndRepsOnlyInItsPhase() {
        #expect(phased("sq", week: 1).sets == 3 && phased("sq", week: 1).reps == 8)
        #expect(phased("sq", week: 2).sets == 5 && phased("sq", week: 2).reps == 5)
        #expect(phased("sq", week: 2, sets: 4).sets == 5, "the phase beats the card's copy of the base")
        #expect(phased("sq", week: 1, sets: 4).sets == 4, "outside the phase the card's own sets stand")
        #expect(phased("press", week: 3).sets == 3 && phased("press", week: 3).reps == 8)
    }

    @Test func aPhaseNeverChangesTheTarget() {
        #expect(phased("sq", week: 1).target == 210)
        #expect(phased("sq", week: 2).target == 220, "progression carries across phases")
    }

    @Test func aLightWeekCutsASetFromThePhasesSets() {
        var preset = PlanFixtures.phased
        preset.lightWeeks = [3]
        let item = item("sq", in: preset)
        let light = StrengthPlanWeek.prescription(item: item, preset: preset, week: 2, base: 200, sets: 3, reps: 8,
                                                  step: 10, metric: .weight, useMetricUnits: false, override: nil)
        #expect(light.sets == 4 && light.setsCut == 1 && light.reps == 5)
    }

    @Test func waveRepsBuildOnThePhasesReps() {
        var preset = PlanFixtures.phased
        preset.strength?.base[0].progression = ProgressionRule(kind: .wave, steps: 3)
        let item = item("sq", in: preset)
        let week3 = StrengthPlanWeek.prescription(item: item, preset: preset, week: 3, base: 200, sets: 3, reps: 8,
                                                  step: 10, metric: .weight, useMetricUnits: false, override: nil)
        #expect(week3.reps == 5 + 3 % 3 && week3.sets == 5)
        let week2 = StrengthPlanWeek.prescription(item: item, preset: preset, week: 2, base: 200, sets: 3, reps: 8,
                                                  step: 10, metric: .weight, useMetricUnits: false, override: nil)
        #expect(week2.reps == 5 + 2)
    }

    @Test func outOfPhaseIsItsOwnStateAndKeepsTheBase() {
        let early = phased("dl", week: 0)
        #expect(early.isOutOfPhase && !early.skipped, "not the taper's Off this week")
        #expect(early.sets == 3 && early.reps == 5, "pulled in early, it keeps its base")
        #expect(!phased("dl", week: 2).isOutOfPhase)
        #expect(!phased("sq", week: 0).isOutOfPhase)
        #expect(!rx("sq", week: 2).isOutOfPhase, "unscoped plans never are")
    }

    @Test func joinsLabelSaysWhenALiftJoins() {
        let planID = UUID()
        let card = StrengthExercise(name: "Deadlift", libraryExerciseID: "conventional-deadlift", plannedSets: 3, plannedReps: 5)
        card.planID = planID
        card.planItemID = "dl"
        let base = StrengthPlanWeek(planID: planID, preset: PlanFixtures.phased, week: 0, lengthWeeks: 4)
        let build = StrengthPlanWeek(planID: planID, preset: PlanFixtures.phased, week: 2, lengthWeeks: 4)
        #expect(base.phaseIndex == 0 && build.phaseIndex == 1)
        #expect(base.joinsLabel(for: card) == "Joins wk 3 · Build")
        #expect(build.joinsLabel(for: card) == nil, "in its phase")

        var dropped = PlanFixtures.phased
        dropped.strength?.base[1].phases = [0]
        let after = StrengthPlanWeek(planID: planID, preset: dropped, week: 2, lengthWeeks: 4)
        #expect(after.joinsLabel(for: card) == "Not in the rest of the plan")
        #expect(base.joinsLabel(for: StrengthExercise(name: "Curl")) == nil, "not a plan card")
    }
}
