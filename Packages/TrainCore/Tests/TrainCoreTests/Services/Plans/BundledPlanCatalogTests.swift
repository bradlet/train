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

    /// The weekday hybrid pair: the same strength week, Monday and Friday
    /// free of lifting, step-and-hold mileage (three weeks, then a light
    /// week), and a long-run sibling that picks up where the base one
    /// reaches so an athlete can switch at matching mileage (research §1.3, §1.8).
    @Test func weekdayHybridPairSharesItsStrengthAndStepsMileageSlowly() throws {
        let base = try #require(PlanCatalog.bundled.first { $0.id == "weekday-hybrid-base-performance" })
        let longRun = try #require(PlanCatalog.bundled.first { $0.id == "weekday-hybrid-base-performance-long-run" })
        #expect(base.strength == longRun.strength, "one strength week, two running ladders")
        #expect(base.sessionCapMinutes == 30 && longRun.sessionCapMinutes == 30, "written for a 30-minute lift budget")
        #expect(PlanFixtures.hybrid.sessionCapMinutes == nil, "an uncapped preset decodes as nil")
        let roundTrip = try PlanCatalog.decode(try JSONEncoder().encode(base))
        #expect(roundTrip.sessionCapMinutes == 30, "the cap survives encoding (snapshots, plan files)")
        let liftDays = Set(try #require(base.strength).base.map(\.day))
        #expect(!liftDays.contains(0) && !liftDays.contains(4), "Monday and Friday stay lift-free")
        for preset in [base, longRun] {
            #expect(preset.level == .building && preset.lengthWeeks == 24 && !preset.isEventPlan)
            #expect(preset.lightWeeks == [4, 8, 12, 16, 20, 24])
            for block in 0..<6 {
                let weeks = (0..<3).map { preset.cardioMiles(forWeek: block * 4 + $0) }
                #expect(Set(weeks).count == 1, "\(preset.id) block \(block + 1) holds one volume")
                #expect(preset.cardioMiles(forWeek: block * 4 + 3) < weeks[0], "then a light week")
                if block > 0 {
                    let step = weeks[0] - preset.cardioMiles(forWeek: block * 4 - 2)
                    #expect(step >= 0 && step <= 5, "\(preset.id) steps within Daniels' ~1 mi per weekly run")
                }
            }
            #expect(preset.cardioSessions(forWeek: 0).filter { $0.key == true }.map(\.day).contains(2), "Wednesday tempo")
        }
        #expect(base.cardioSessions(forWeek: 0).allSatisfy { $0.day <= 4 }, "base plan runs weekdays only")
        #expect(longRun.cardioSessions(forWeek: 0).contains { $0.day == 5 && $0.type == "Long Run" })
        let overlap = (0..<24).map(base.cardioMiles).contains { miles in miles >= longRun.cardioMiles(forWeek: 0) }
        #expect(overlap, "the base plan reaches the long-run plan's starting mileage")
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
