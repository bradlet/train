//
//  PlanMatcherTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanMatcher Tests

struct PlanMatcherTests {

    /// A steady dumbbell-and-bike plan for health, written for postpartum.
    private var dumbbell: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.id = "fixture-dumbbell"
        preset.level = .foundational
        preset.goals = [.health]
        preset.audience = [PlanAudience(.postpartum)]
        preset.strength = PresetStrength(base: [PresetStrengthItem(id: "db", day: 0, lift: "dumbbell-bench-press", sets: 3, reps: 10)])
        preset.cardio = PresetCardio(weeks: [PresetCardioWeek(week: 1, sessions: [PresetCardioSession(day: 2, type: "Bike", duration: 30)])])
        return preset
    }

    /// A marathon race plan (fixture race re-labelled).
    private var marathon: PlanPreset {
        var preset = PlanFixtures.race
        preset.id = "fixture-marathon"
        preset.event = .marathon
        return preset
    }

    private var matcher: PlanMatcher {
        PlanMatcher([PlanFixtures.race, marathon, PlanFixtures.hybrid, dumbbell])
    }

    private func ids(_ matches: [PlanMatch]) -> [String] { matches.map(\.id) }

    @Test func browsingEveryGoalLeavesRacePrepOut() {
        #expect(ids(matcher.matches(PlanQuery())) == ["fixture-hybrid", "fixture-dumbbell"])
    }

    @Test func theRaceGoalShowsOnlyRacePlansNarrowedByDistance() {
        #expect(ids(matcher.matches(PlanQuery(goal: .race))) == ["fixture-race", "fixture-marathon"])
        #expect(ids(matcher.matches(PlanQuery().choosing(event: .marathon))) == ["fixture-marathon"])
    }

    @Test func otherGoalsNeverIncludeRacePlans() {
        var raceWithEndurance = PlanFixtures.race
        raceWithEndurance.goals = [.race, .endurance]
        let matcher = PlanMatcher([raceWithEndurance, PlanFixtures.hybrid])
        #expect(ids(matcher.matches(PlanQuery(goal: .endurance))) == ["fixture-hybrid"])
        #expect(ids(matcher.matches(PlanQuery(goal: .strength))) == ["fixture-hybrid"])
        #expect(matcher.matches(PlanQuery(goal: .muscle)).isEmpty)
    }

    @Test func filtersNarrowByEachFacet() {
        #expect(ids(matcher.matches(PlanQuery(categories: [.hybrid]))) == ["fixture-hybrid", "fixture-dumbbell"])
        #expect(ids(matcher.matches(PlanQuery(levels: [.foundational]))) == ["fixture-dumbbell"])
        #expect(ids(matcher.matches(PlanQuery(maxDaysPerWeek: 3))) == ["fixture-dumbbell"], "hybrid trains 4 days")
        #expect(ids(matcher.matches(PlanQuery(goal: .race, length: .ongoing))).isEmpty)
        #expect(ids(matcher.matches(PlanQuery(goal: .race, length: .fixed))) == ["fixture-race", "fixture-marathon"])
    }

    @Test func audienceMatchesGroupsAndFocuses() {
        // hybrid suits men and women in general; dumbbell is written for postpartum.
        #expect(ids(matcher.matches(PlanQuery(audience: [PlanAudience(.womensHealth)]))) == ["fixture-hybrid", "fixture-dumbbell"])
        #expect(ids(matcher.matches(PlanQuery(audience: [PlanAudience(.mensHealth)]))) == ["fixture-hybrid"])
        #expect(ids(matcher.matches(PlanQuery(audience: [PlanAudience(.postpartum)]))) == ["fixture-dumbbell"], "a general plan never answers a focus")
        #expect(matcher.matches(PlanQuery(audience: [PlanAudience(.lifeStage)])).isEmpty)
        #expect(ids(matcher.matches(PlanQuery(audience: [PlanAudience(.lifeStage), PlanAudience(.postpartum)]))) == ["fixture-dumbbell"])
    }

    @Test func equipmentRanksAndMarksButNeverHides() {
        let found = matcher.matches(PlanQuery(ownedEquipment: [.dumbbells]))
        #expect(ids(found) == ["fixture-hybrid", "fixture-dumbbell"], "one item missing each: the given order stands")
        #expect(found.first?.unmetEquipment == [EquipmentRequirement([.barbell])])
        #expect(found.last?.unmetEquipment == [EquipmentRequirement([.bike])])
        let all = matcher.matches(PlanQuery(ownedEquipment: [.dumbbells, .bike]))
        #expect(ids(all) == ["fixture-dumbbell", "fixture-hybrid"])
        #expect(all.first?.unmetEquipment.isEmpty == true)
        #expect(matcher.matches(PlanQuery()).allSatisfy { $0.unmetEquipment.isEmpty }, "no equipment set, nothing marked")
    }

    @Test func equipmentKeepsTheGivenOrderAmongEquals() {
        let found = matcher.matches(PlanQuery(goal: .race, ownedEquipment: []))
        #expect(ids(found) == ["fixture-race", "fixture-marathon"])
    }

    @Test func everyGoalSectionsByPrimaryGoal() {
        var both = dumbbell
        both.id = "fixture-both"
        both.goals = [.strength, .health]
        let sections = PlanMatcher([PlanFixtures.hybrid, dumbbell, both, PlanFixtures.phased]).sections(PlanQuery())
        #expect(sections.map(\.id) == ["goal.endurance", "goal.strength", "goal.health", "goal.none"])
        #expect(sections.map { $0.matches.map(\.id) } == [["fixture-hybrid"], ["fixture-both"], ["fixture-dumbbell"], ["custom-phased"]])
        #expect(sections[1].title == "Get stronger")
    }

    @Test func raceSectionsByDistance() {
        let sections = matcher.sections(PlanQuery(goal: .race))
        #expect(sections.map(\.title) == ["10K", "Marathon"])
        var unnamed = PlanFixtures.race
        unnamed.event = nil
        #expect(PlanMatcher([unnamed]).sections(PlanQuery(goal: .race)).map(\.title) == ["Other races"])
    }

    @Test func otherGoalsSectionByDiscipline() {
        var lifting = PlanFixtures.phased
        lifting.goals = [.strength]
        let sections = PlanMatcher([PlanFixtures.hybrid, lifting]).sections(PlanQuery(goal: .strength))
        #expect(sections.map(\.title) == ["Strength", "Hybrid"])
    }

    @Test func countsFollowTheFilters() {
        let counts = matcher.goalCounts(PlanQuery())
        #expect(counts[.race] == 2 && counts[.endurance] == 1 && counts[.health] == 1 && counts[.muscle] == 0)
        #expect(matcher.raceCounts(PlanQuery()) == [.tenK: 1, .marathon: 1])
        #expect(matcher.raceCounts(PlanQuery(levels: [.challenging])).isEmpty)
        #expect(matcher.goalCounts(PlanQuery(goal: .health, levels: [.building]))[.endurance] == 1, "the query's own goal is ignored")
    }

    @Test func ownPlansMatchWithoutCollapsingRaceOrLevel() {
        let custom = PlanFixtures.phased // goals nil, foundational, strength
        #expect(PlanMatcher.matchesOwn(custom, PlanQuery()))
        #expect(PlanMatcher.matchesOwn(custom, PlanQuery(levels: [.challenging])), "level is ignored")
        #expect(!PlanMatcher.matchesOwn(custom, PlanQuery(goal: .strength)), "no goals: only when browsing every goal")
        #expect(!PlanMatcher.matchesOwn(custom, PlanQuery(categories: [.endurance])))
        #expect(PlanMatcher.matchesOwn(PlanFixtures.race, PlanQuery()), "an own race plan isn't collapsed")
        #expect(PlanMatcher.matchesOwn(PlanFixtures.race, PlanQuery(goal: .race, event: .tenK)))
        #expect(!PlanMatcher.matchesOwn(PlanFixtures.race, PlanQuery(goal: .race, event: .marathon)))
        #expect(PlanMatcher.matchesOwn(PlanFixtures.hybrid, PlanQuery(goal: .strength)))
    }

    @Test func bundledRacePlansAllCollapseOnTheLanding() {
        let matcher = PlanMatcher(PlanCatalog.bundled)
        let landing = matcher.matches(PlanQuery())
        #expect(!landing.isEmpty && landing.allSatisfy { !$0.preset.isEventPlan })
        let raceTotal = matcher.raceCounts(PlanQuery()).values.reduce(0, +)
        #expect(landing.count + raceTotal == PlanCatalog.bundled.count, "every bundled plan is reachable from the landing")
    }
}
