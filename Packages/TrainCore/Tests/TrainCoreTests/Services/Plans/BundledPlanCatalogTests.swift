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

    /// Counts sentences by their closing `.`, `!` or `?` followed by a space or
    /// the end, so a decimal like "2.5" isn't split.
    static func sentenceCount(_ text: String) -> Int {
        text.matches(of: try! Regex(#"[.!?](\s|$)"#)).count
    }

    @Test func sentenceCountIgnoresDecimals() {
        #expect(Self.sentenceCount("Run 2.5 miles. Then rest!") == 2)
        #expect(Self.sentenceCount("") == 0)
    }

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

    /// The postpartum ladder (research §3.7): weekends free, straight sets
    /// under 15 minutes, no ⚡ sessions, walking only for tier I's first
    /// block, walk/run from week 5, and tier II starting near where tier I
    /// ends and reaching continuous easy runs.
    @Test func postpartumLadderKeepsWeekendsFreeAndRunningGated() throws {
        let one = try #require(PlanCatalog.bundled.first { $0.id == "postpartum-return-1" })
        let two = try #require(PlanCatalog.bundled.first { $0.id == "postpartum-return-2" })
        func minutes(_ preset: PlanPreset, _ week: Int) -> Double {
            preset.cardioSessions(forWeek: week).reduce(0) { $0 + ($1.duration ?? 0) }
        }
        for preset in [one, two] {
            #expect(preset.level == .foundational && preset.lengthWeeks == 12 && !preset.isEventPlan)
            #expect(preset.lightWeeks == [4, 8, 12])
            #expect(preset.sessionCapMinutes == 15)
            let strength = try #require(preset.strength).base
            #expect(strength.allSatisfy { $0.day <= 4 }, "\(preset.id) lifts on weekdays only")
            #expect(strength.allSatisfy { $0.progression?.kind == .hold }, "light dumbbells: the athlete steps up")
            #expect(strength.allSatisfy { !($0.notes ?? "").hasPrefix("A1") && !($0.notes ?? "").hasPrefix("A2") }, "no supersets")
            for week in 0..<12 {
                let sessions = preset.cardioSessions(forWeek: week)
                #expect(sessions.allSatisfy { $0.day <= 4 }, "\(preset.id) week \(week + 1) keeps the weekend free")
                #expect(sessions.allSatisfy { $0.key != true }, "no hard sessions")
            }
        }
        for week in 0..<4 {
            #expect(one.cardioSessions(forWeek: week).allSatisfy { $0.type == "Walk" }, "tier I walks only until week 5")
        }
        for week in 4..<12 {
            #expect(one.cardioSessions(forWeek: week).contains { $0.name == "Walk/run" && ($0.notes ?? "").contains("12 weeks") },
                    "walk/run from week 5, with the 12-week gate in its notes")
        }
        #expect(abs(minutes(two, 0) - minutes(one, 10)) <= 10, "tier II starts near where tier I ends")
        for week in 8..<11 {
            #expect(two.cardioSessions(forWeek: week).filter { $0.name == "Easy run" }.count == 2, "continuous easy runs by the last block")
        }
    }

    @Test func everyPresetHasPromoCopyAndSources() {
        for preset in PlanCatalog.bundled {
            #expect(!preset.goodFit.isEmpty && !preset.notFor.isEmpty, "\(preset.id)")
            #expect(Self.sentenceCount(preset.summary) <= 3, "\(preset.id): a summary is at most three sentences")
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
