//
//  PlanCopyTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanCopy Tests

struct PlanCopyTests {

    private func name(_ item: PresetStrengthItem) -> String { item.id }

    @Test func phaseStrengthLinesListWhatEachPhaseChanges() {
        #expect(PlanCopy.phaseStrengthLines(PlanFixtures.phased, name: name) == ["Base: dl off", "Build: sq 5×5"])
    }

    @Test func plansWithoutPhaseChangesHaveNoLines() {
        #expect(PlanCopy.phaseStrengthLines(PlanFixtures.hybrid, name: name).isEmpty)
        #expect(PlanCopy.phaseStrengthLines(PlanFixtures.race, name: name).isEmpty)
    }

    @Test func phasesSharingANameAreNumbered() {
        var plan = PlanFixtures.phased
        plan.phases = [PlanPhase(name: .build, weeks: [1, 2]), PlanPhase(name: .build, weeks: [3, 4])]
        #expect(PlanCopy.phaseStrengthLines(plan, name: name) == ["Build 1: dl off", "Build 2: sq 5×5"])
        #expect(PlanPhase.label(at: 0, in: PlanFixtures.phased.phases) == "Base")
        #expect(PlanPhase.label(at: 5, in: plan.phases) == nil)
    }
}

// MARK: - PlanCopy Equipment Tests

struct PlanCopyEquipmentTests {

    @Test func needsListsEachUnmetRequirement() {
        #expect(PlanCopy.equipmentNeeds([]) == nil)
        #expect(PlanCopy.equipmentNeeds([EquipmentRequirement([.barbell])]) == "Needs barbell & plates")
        #expect(PlanCopy.equipmentNeeds([EquipmentRequirement([.barbell]), EquipmentRequirement([.kettlebell, .dumbbells])])
                == "Needs barbell & plates, dumbbells or kettlebell")
    }

    @Test func summaryNamesWhatAPlanNeeds() {
        #expect(PlanCopy.equipmentSummary([], hasStrength: false) == nil)
        #expect(PlanCopy.equipmentSummary([], hasStrength: true) == "Bodyweight only")
        #expect(PlanCopy.equipmentSummary([EquipmentRequirement([.bike]), EquipmentRequirement([.dumbbells, .kettlebell])], hasStrength: true)
                == "Bike · Dumbbells or kettlebell")
    }
}
