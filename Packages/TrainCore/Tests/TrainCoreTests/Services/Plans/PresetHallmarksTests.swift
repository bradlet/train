//
//  PresetHallmarksTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PresetHallmarks Tests

struct PresetHallmarksTests {

    /// A 6-week foundational race plan: three runs a week, sound by construction.
    private func plan(weeks volumes: [Double], longShare: Double = 0.4, level: PlanLevel = .foundational, keys: Int = 1) -> PlanPreset {
        var preset = PlanFixtures.race
        preset.level = level
        preset.unit = "mi"
        preset.lengthWeeks = volumes.count
        preset.phases = [PlanPhase(name: .build, weeks: [1, volumes.count - 1]), PlanPhase(name: .taper, weeks: [volumes.count, volumes.count])]
        preset.lightWeeks = [4]
        preset.cardio = PresetCardio(weeks: volumes.enumerated().map { index, volume in
            let long = volume * longShare
            var sessions = [
                PresetCardioSession(day: 1, type: "Easy Run", distance: (volume - long) / 2),
                PresetCardioSession(day: 3, type: "Tempo Run", distance: (volume - long) / 2, key: keys >= 2),
                PresetCardioSession(day: 6, type: index == volumes.count - 1 ? "Race" : "Long Run", distance: index == volumes.count - 1 ? 3.1 : long, key: true),
            ]
            if index == volumes.count - 1 { sessions[1].distance = (volume - long) / 2 }
            return PresetCardioWeek(week: index + 1, sessions: sessions)
        })
        return preset
    }

    private func rules(_ preset: PlanPreset) -> Set<String> {
        Set(PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library).map(\.rule))
    }

    @Test func aSoundPlanPasses() {
        let preset = plan(weeks: [10, 11, 12, 10, 12, 7])
        #expect(PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library).isEmpty)
    }

    @Test func h1CatchesBigJumpsButNotReturnsFromACutback() {
        #expect(rules(plan(weeks: [10, 13, 12, 10, 12, 7])).contains("H1"), "30% jump")
        #expect(!rules(plan(weeks: [10, 12, 9, 12, 12, 7])).contains("H1"), "back to 12 after a 9 is no jump")
        #expect(!rules(plan(weeks: [10, 12.4, 12, 10, 12, 7], level: .challenging)).contains("H1"), "24% is fine for a challenging plan")
    }

    @Test func h2RequiresCutbacksAndH3LighterLightWeeks() {
        var preset = plan(weeks: [10, 11, 12, 12, 12, 7])
        preset.lightWeeks = []
        #expect(rules(preset).contains("H2"), "five building weeks in a foundational plan")
        preset.lightWeeks = [4]
        #expect(rules(preset).contains("H3"), "a light week as big as the week before")
        preset.cardio?.weeks[3].sessions[0].distance = 2
        #expect(!rules(preset).contains("H2") && !rules(preset).contains("H3"))
    }

    @Test func h4ChecksTheTaper() {
        var noTaper = plan(weeks: [10, 11, 12, 10, 12, 7])
        noTaper.phases = [PlanPhase(name: .build, weeks: [1, 6])]
        #expect(rules(noTaper).contains("H4"))
        #expect(rules(plan(weeks: [10, 11, 12, 10, 12, 20])).contains("H4"), "barely cut")
        var marathon = plan(weeks: [10, 11, 12, 10, 12, 7])
        marathon.cardio?.weeks[5].sessions[2].distance = 26.2
        #expect(rules(marathon).contains("H4"), "a marathon needs two taper weeks")
    }

    @Test func h5LongRunShareIsPerLevel() {
        #expect(!rules(plan(weeks: [10, 11, 12, 10, 12, 7], longShare: 0.5)).contains("H5"))
        #expect(rules(plan(weeks: [10, 11, 12, 10, 12, 7], longShare: 0.5, level: .challenging)).contains("H5"))
    }

    @Test func h6LimitsKeySessions() {
        #expect(rules(plan(weeks: [10, 11, 12, 10, 12, 7], keys: 2)).isEmpty || !rules(plan(weeks: [10, 11, 12, 10, 12, 7], keys: 2)).contains("H6"))
        var allKey = plan(weeks: [10, 11, 12, 10, 12, 7], keys: 2)
        allKey.cardio?.weeks[0].sessions[0].key = true
        #expect(rules(allKey).contains("H6"), "three key sessions in a foundational plan, and no easy run")
    }

    @Test func strengthHallmarks() {
        var hybrid = PlanFixtures.hybrid
        hybrid.lengthWeeks = 3
        hybrid.anchor = .start
        hybrid.phases = [PlanPhase(name: .build, weeks: [1, 2]), PlanPhase(name: .peak, weeks: [3, 3])]
        hybrid.cardio?.weeks = (1...3).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4), PresetCardioSession(day: 5, type: "Long Run", distance: 4, key: true)]) }
        hybrid.strength?.phaseRules = ["peak": .full]
        let found = rules(hybrid)
        #expect(found.contains("H7"), "full strength at peak")
        #expect(!found.contains("H8"), "RDL Thursday, key Saturday")
        hybrid.strength?.base[2].day = 4
        #expect(rules(hybrid).contains("H8"), "RDL Friday before Saturday's key run")
        hybrid.strength?.base = [PresetStrengthItem(id: "sq", day: 0, lift: "back-squat", sets: 3, reps: 30)]
        let lone = rules(hybrid)
        #expect(lone.contains("H9") && lone.contains("H10"))
    }

    @Test func everyBundledPresetPassesTheHallmarks() {
        for preset in PlanCatalog.bundled {
            let found = PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library)
            #expect(found.isEmpty, "\(preset.id): \(found)")
        }
    }
}
