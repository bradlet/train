//
//  BundledPlanCatalogTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Bundled Plan Catalog Tests

struct BundledPlanCatalogTests {

    @Test func everyCategoryShipsSeveralPlansAcrossLevels() {
        let presets = PlanCatalog.bundled
        #expect(presets.count >= 15)
        for category in PlanCategory.allCases {
            #expect(presets.filter { $0.category == category }.count >= 3, "\(category)")
        }
        #expect(Set(presets.map(\.level)) == Set(PlanLevel.allCases))
        #expect(Set(presets.map(\.id)).count == presets.count, "ids are unique")
    }

    @Test func everyRacePlanNamesItsEvent() {
        let racePlans = PlanCatalog.bundled.filter(\.isEventPlan)
        #expect(racePlans.count >= 9)
        for preset in racePlans { #expect(preset.event != nil, "\(preset.id)") }
        #expect(PlanCatalog.bundled.filter { !$0.isEventPlan }.allSatisfy { $0.event == nil })
    }

    @Test func marathonsComeInEveryLevelForRunnersAndHybridAthletes() {
        let marathons = PlanCatalog.bundled.filter { $0.event == .marathon }
        for level in PlanLevel.allCases {
            for category in [PlanCategory.endurance, .hybrid] {
                #expect(marathons.contains { $0.level == level && $0.category == category }, "\(level) \(category) marathon")
            }
        }
    }

    @Test func everyPresetHasPromoCopyAndSources() {
        for preset in PlanCatalog.bundled {
            #expect(!preset.goodFit.isEmpty && !preset.notFor.isEmpty, "\(preset.id)")
            #expect(!(preset.sources ?? []).isEmpty, "\(preset.id) cites what it builds on")
            #expect((preset.research ?? []).allSatisfy { $0.hasPrefix("docs/research/") }, "\(preset.id)")
        }
    }

    @Test func everyPresetLaysOutAndAppliesCleanly() throws {
        for preset in PlanCatalog.bundled {
            let context = ModelContext(TrainSchema.makeInMemoryContainer())
            let outcome = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(7 * 20 + 6), longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday)
            if let race = preset.cardio.map({ _ in preset }), race.anchor == .race {
                let last = try context.fetch(FetchDescriptor<Exercise>()).max { $0.date < $1.date }
                #expect(last?.type == .race && last?.date == PlanFixtures.day(7 * 20 + 6), "\(preset.id): the race lands on race day")
            }
            #expect(outcome.cardsAdded.count + outcome.cardsAdopted.count + outcome.cardsSkipped.count == (preset.strength?.base.count ?? 0), "\(preset.id)")
        }
    }
}
