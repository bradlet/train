//
//  HybridPlanCouplingTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - HybridPlanCoupling Tests

struct HybridPlanCouplingTests {

    /// A strength-only steady preset: legs Friday (day 4 in Monday weeks).
    private var runnersStrength: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.id = "fixture-strength"
        preset.disciplines = [.strength]
        preset.cardio = nil
        preset.strength?.phaseRules = nil
        preset.strength?.base = [
            PresetStrengthItem(id: "sq", day: 4, lift: "back-squat", sets: 3, reps: 5),
            PresetStrengthItem(id: "row", day: 1, group: "group-row", sets: 3, reps: 8),
        ]
        return preset
    }

    /// The race fixture as a 3-week program with build/peak/taper.
    private var racePlan: PlanPreset {
        var preset = PlanFixtures.race
        preset.phases = [PlanPhase(name: .build, weeks: [1, 1]), PlanPhase(name: .peak, weeks: [2, 2]), PlanPhase(name: .taper, weeks: [3, 3])]
        return preset
    }

    @Test func hybridPlansFallBackOnTheCoupling() {
        var hybrid = PlanFixtures.hybrid
        hybrid.strength?.phaseRules = nil
        #expect(hybrid.strengthRule(for: .peak) == .maintain)
        #expect(hybrid.strengthRule(for: .taper) == .lightOnce)
        #expect(hybrid.strengthRule(for: .race) == .primerOnly)
        #expect(hybrid.strengthRule(for: .build) == .full)
        #expect(runnersStrength.strengthRule(for: .peak) == .full, "strength-only plans have no cardio to couple to")
    }

    @Test func attachingAdoptsTheCardioArc() {
        var strength = runnersStrength
        strength.strength?.phaseRules = ["taper": .off]
        let merged = HybridPlanCoupling.attach(strength: strength, to: racePlan)
        #expect(merged.lengthWeeks == 3 && merged.phases == racePlan.phases && merged.lightWeeks == [2])
        #expect(merged.strengthRule(for: .peak) == .maintain)
        #expect(merged.strengthRule(for: .taper) == .off, "the preset's own rule wins")
        #expect(merged.disciplines == [.strength])
    }

    @Test func representativeWeekIsTheFirstFullBuildWeek() {
        // Race fixture week 1 (build): easy Tue, key tempo Thu, key long Sun (Monday weeks, no rotation).
        let classes = HybridPlanCoupling.representativeClasses(racePlan, rotation: 0, firstWeekday: 2)
        #expect(classes[2] == .easy && classes[4] == .key && classes[0] == .key && classes[1] == .rest)
    }

    @Test func liftDaysMoveOffTheDayBeforeAKeySession() {
        // Squat on Friday sits before... Saturday is rest; make Saturday key to force a move.
        var cardio = Array(repeating: CardioDayClass.rest, count: 7)
        cardio[6] = .key
        let cards = PlanMaterializer.cards(runnersStrength, rotation: 0, firstWeekday: 2, library: PlanFixtures.library, groups: PlanFixtures.groups)
        #expect(cards.first { $0.id == "sq" }?.weekdayIndex == 5)
        let arranged = HybridPlanCoupling.arranged(cards, cardio: cardio, strategy: .stack, pinned: [], groups: PlanFixtures.groups, library: PlanFixtures.library)
        let squatDay = arranged.first { $0.id == "sq" }!.weekdayIndex
        #expect(PlacementRules.verdict(.lower, day: squatDay, cardio: cardio, strategy: .stack).conflict == nil)
        let pinned = HybridPlanCoupling.arranged(cards, cardio: cardio, strategy: .stack, pinned: Set(0..<7), groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(pinned == cards, "pinned days never move")
    }

    @Test func attachSharesTheParentsWeeksAndNudges() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let parent = try PlanApplier.apply(racePlan, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        PlanShifter.nudge(parent, fromWeek: 0, byDays: 7, in: context)
        let child = try PlanApplier.attach(runnersStrength, to: parent, firstWeekday: 2, strategy: .stack, pinned: [], in: context).plan
        #expect(child.parentPlanID == parent.id && child.startDate == parent.startDate && child.lengthWeeks == 3)
        #expect(child.shifts == parent.shifts, "starts on the parent's current dates")
        #expect(child.preset?.strengthRule(for: .peak) == .maintain)
        PlanShifter.nudge(parent, fromWeek: 1, byDays: 7, in: context)
        #expect(child.shifts.count == 2 && child.calendar.weekStart(1) == parent.calendar.weekStart(1))
        PlanShifter.undoNudge(parent, in: context)
        #expect(child.shifts == parent.shifts)
        #expect(throws: PlanApplyError.trackBusy(.strength, planName: child.name)) {
            try PlanApplier.attach(runnersStrength, to: parent, firstWeekday: 2, strategy: .stack, pinned: [], in: context)
        }
    }

    @Test func onlyStrengthPresetsAttachToCardioPlans() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let parent = try PlanApplier.apply(racePlan, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        #expect(HybridPlanCoupling.attachedLayout(strength: PlanFixtures.hybrid, parent: parent, firstWeekday: 2, strategy: .stack, pinned: [], groups: [:], library: [:]) == nil)
        let layout = HybridPlanCoupling.attachedLayout(strength: runnersStrength, parent: parent, firstWeekday: 2, strategy: .stack, pinned: [], groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(layout?.layout.sessions.isEmpty == true && layout?.layout.cards.count == 2)
    }

    @Test func aPlanWithPhaseScopedLiftsKeepsItsOwnPhases() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let parent = try PlanApplier.apply(racePlan, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        #expect(HybridPlanCoupling.attachedLayout(strength: PlanFixtures.phased, parent: parent, firstWeekday: 2, strategy: .stack, pinned: [], groups: PlanFixtures.groups, library: PlanFixtures.library) == nil)
        #expect(throws: PlanApplyError.cannotAttach) {
            try PlanApplier.attach(PlanFixtures.phased, to: parent, firstWeekday: 2, strategy: .stack, pinned: [], in: context)
        }
    }
}
