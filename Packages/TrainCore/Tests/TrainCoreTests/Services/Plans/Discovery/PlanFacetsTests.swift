//
//  PlanFacetsTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanFacets Tests

struct PlanFacetsTests {

    private func lift(_ id: String, day: Int = 0, lift: String? = nil, group: String? = nil, name: String? = nil) -> PresetStrengthItem {
        PresetStrengthItem(id: id, day: day, lift: lift, group: group, sets: 3, reps: 5, name: name)
    }

    @Test func copiesThePlansDescriptiveFacets() {
        let race = PlanFacets(PlanFixtures.race)
        #expect(race.goals == [.race] && race.isEventPlan && race.event == .tenK)
        #expect(race.category == .endurance && race.level == .foundational)
        #expect(!race.isSteady && race.lengthWeeks == 3)
        #expect(race.audience == [PlanAudience(.mensHealth), PlanAudience(.womensHealth)])
    }

    @Test func daysPerWeekJoinsCardioAndLiftDays() {
        #expect(PlanFacets(PlanFixtures.race).daysPerWeek == 3)
        #expect(PlanFacets(PlanFixtures.hybrid).daysPerWeek == 4, "runs Wed/Sat, lifts Sun/Wed… days 0,2,3,5")
        #expect(PlanFacets(PlanFixtures.phased).daysPerWeek == 2)
    }

    @Test func fixedLiftsNeedTheirOwnGear() {
        #expect(PlanFacets(PlanFixtures.phased).equipment == [EquipmentRequirement([.barbell])], "squat, deadlift, press all barbell, once")
    }

    @Test func aGroupWithABodyweightMemberNeedsNothing() {
        // group-row includes the inverted row, so only the barbell lifts count.
        #expect(PlanFacets(PlanFixtures.hybrid).equipment == [EquipmentRequirement([.barbell])])
    }

    @Test func aGroupNeedsAnyOneMembersGear() {
        let group = MovementGroup(id: "group-test", name: "Test", members: [
            GroupMember(libraryID: "goblet-squat", name: "Goblet", muscleGroup: .quads, primaryMetric: .weight),
            GroupMember(libraryID: "kb", name: "KB", muscleGroup: .quads, primaryMetric: .weight),
        ])
        let library = [
            "goblet-squat": LibraryExercise(id: "goblet-squat", name: "Goblet", details: "", muscleGroup: .quads, equipment: "Dumbbells", difficulty: "Beginner"),
            "kb": LibraryExercise(id: "kb", name: "KB", details: "", muscleGroup: .quads, equipment: "Kettlebell", difficulty: "Beginner"),
        ]
        var preset = PlanFixtures.phased
        preset.strength = PresetStrength(base: [lift("g", group: "group-test")])
        let facets = PlanFacets(preset, library: library, groups: ["group-test": group])
        #expect(facets.equipment == [EquipmentRequirement([.dumbbells, .kettlebell])])
        #expect(facets.unmetEquipment(owned: Set([PlanEquipment.kettlebell])).isEmpty)
        #expect(facets.unmetEquipment(owned: Set([PlanEquipment.barbell])) == facets.equipment)
    }

    @Test func anAlternativeAlreadyImpliedIsDropped() {
        let group = MovementGroup(id: "group-test", name: "Test", members: [
            GroupMember(libraryID: "dumbbell-bench-press", name: "DB Bench", muscleGroup: .chest, primaryMetric: .weight),
            GroupMember(libraryID: "back-squat", name: "Squat", muscleGroup: .quads, primaryMetric: .weight),
        ])
        var preset = PlanFixtures.phased
        preset.strength = PresetStrength(base: [lift("g", group: "group-test"), lift("db", lift: "dumbbell-bench-press")])
        #expect(PlanFacets(preset, groups: ["group-test": group]).equipment == [EquipmentRequirement([.dumbbells])],
                "needing dumbbells anyway covers 'dumbbells or barbell'")
    }

    @Test func customLiftsAndUnknownGroupsAddNothing() {
        var preset = PlanFixtures.phased
        preset.strength = PresetStrength(base: [lift("c", name: "Sandbag Carry"), lift("u", group: "group-nope")])
        #expect(PlanFacets(preset).equipment.isEmpty)
    }

    @Test func cardioTypesAndExtrasAddRequirements() {
        var preset = PlanFixtures.race
        preset.cardio?.weeks[0].sessions.append(PresetCardioSession(day: 2, type: ExerciseType.bike.rawValue, duration: 45))
        preset.extraEquipment = [.pool, .bike]
        let facets = PlanFacets(preset)
        #expect(facets.equipment == [EquipmentRequirement([.bike]), EquipmentRequirement([.pool])])
        #expect(facets.unmetEquipment(owned: [.bike]) == [EquipmentRequirement([.pool])])
    }

    @Test func runningPlansNeedNothing() {
        #expect(PlanFacets(PlanFixtures.race).equipment.isEmpty)
    }
}
