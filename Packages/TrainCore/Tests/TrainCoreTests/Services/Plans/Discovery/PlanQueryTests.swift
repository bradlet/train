//
//  PlanQueryTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanQuery Tests

struct PlanQueryTests {

    @Test func anEmptyQueryCountsNoFilters() {
        let query = PlanQuery()
        #expect(query.isEmpty && query.activeFilterCount == 0 && query.filterSummary.isEmpty)
    }

    @Test func openingQueriesFollowTheDiscipline() {
        #expect(PlanQuery.opening(for: .cardio).categories == [.endurance, .hybrid])
        #expect(PlanQuery.opening(for: .strength).categories == [.strength, .hybrid])
        #expect(PlanQuery.opening(for: nil).isEmpty)
    }

    @Test func filterCountIgnoresGoalAndDistance() {
        var query = PlanQuery(goal: .race, event: .marathon)
        #expect(query.activeFilterCount == 0 && !query.isEmpty)
        query.levels = [.building, .challenging]
        query.ownedEquipment = []
        query.maxDaysPerWeek = 3
        query.length = .ongoing
        query.audience = [PlanAudience(.postpartum)]
        query.categories = [.hybrid]
        #expect(query.activeFilterCount == 6)
        #expect(query.withoutFilters == PlanQuery(goal: .race, event: .marathon))
    }

    @Test func choosingAGoalDropsADistanceOffRace() {
        let race = PlanQuery(levels: [.building]).choosing(event: .halfMarathon)
        #expect(race.goal == .race && race.event == .halfMarathon && race.levels == [.building])
        #expect(race.choosing(.race).event == .halfMarathon)
        let strength = race.choosing(.strength)
        #expect(strength.goal == .strength && strength.event == nil && strength.levels == [.building])
        #expect(race.choosing(event: nil).event == nil && race.choosing(event: nil).goal == .race)
    }

    @Test func summaryNamesEachFacet() {
        let query = PlanQuery(
            categories: [.hybrid], levels: [.foundational],
            audience: [PlanAudience(.age50Plus)], ownedEquipment: [.kettlebell, .dumbbells, .bodyweight],
            maxDaysPerWeek: 3, length: .fixed
        )
        #expect(query.filterSummary == ["Hybrid", "Foundational", "≤ 3 days", "Fixed length", "Dumbbells, Kettlebell", "Age 50+"])
        #expect(PlanQuery(ownedEquipment: []).filterSummary == ["Bodyweight only"])
        #expect(PlanQuery(maxDaysPerWeek: 1).filterSummary == ["≤ 1 day"])
    }

    @Test func queriesRoundTripThroughCodable() throws {
        let query = PlanQuery(goal: .race, event: .tenK, categories: [.endurance], levels: [.building],
                              audience: [PlanAudience(.womensHealth)], ownedEquipment: [.bike], maxDaysPerWeek: 4, length: .fixed)
        let decoded = try JSONDecoder().decode(PlanQuery.self, from: JSONEncoder().encode(query))
        #expect(decoded == query)
    }
}

// MARK: - PlanQuery Audience Toggle Tests

struct PlanQueryAudienceToggleTests {

    @Test func aGroupTogglesOnWholeAndOffWithItsFocuses() {
        let on = PlanQuery().togglingAudience(.womensHealth)
        #expect(on.audience == [PlanAudience(.womensHealth)] && on.looksFor(.womensHealth))
        let narrowed = on.togglingAudience(.postpartum).togglingAudience(.lifeStage)
        #expect(narrowed.togglingAudience(.womensHealth).audience == [PlanAudience(.lifeStage)])
    }

    @Test func aFocusNarrowsItsGroupAndTheLastOneWidensBack() {
        let one = PlanQuery().togglingAudience(.womensHealth).togglingAudience(.postpartum)
        #expect(one.audience == [PlanAudience(.postpartum)])
        let two = one.togglingAudience(.pregnancy)
        #expect(two.audience == [PlanAudience(.postpartum), PlanAudience(.pregnancy)])
        #expect(two.togglingAudience(.pregnancy).togglingAudience(.postpartum).audience == [PlanAudience(.womensHealth)])
    }

    @Test func aFocusOnItsOwnSwitchesItsGroupOn() {
        let query = PlanQuery().togglingAudience(.teen)
        #expect(query.audience == [PlanAudience(.teen)] && query.looksFor(.lifeStage) && !query.looksFor(.womensHealth))
    }
}
