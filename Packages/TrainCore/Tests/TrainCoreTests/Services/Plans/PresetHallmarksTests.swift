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

    /// A building hybrid whose week loads every region with 4+ sets.
    private var balancedHybrid: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.strength?.base = [
            PresetStrengthItem(id: "bench", day: 0, lift: "dumbbell-bench-press", sets: 4, reps: 8),
            PresetStrengthItem(id: "row", day: 0, lift: "seated-cable-row", sets: 4, reps: 10),
            PresetStrengthItem(id: "squat", day: 3, lift: "goblet-squat", sets: 4, reps: 10),
            PresetStrengthItem(id: "rdl", day: 3, lift: "dumbbell-romanian-deadlift", sets: 4, reps: 10),
        ]
        return preset
    }

    @Test func h10ExemptsTimeAndDistanceLifts() {
        var preset = balancedHybrid
        preset.strength?.base.append(PresetStrengthItem(id: "abs", day: 3, lift: "ab-circuit"))
        #expect(!rules(preset).contains("H10"), "a timed Ab Circuit plans a time, not sets × reps")
        preset.strength?.base.append(PresetStrengthItem(id: "curl", day: 3, lift: "dumbbell-curl"))
        #expect(rules(preset).contains("H10"), "a weight lift still needs sets × reps")
    }

    @Test func h11NeedsFourSetsPerRegionInBuildingPlans() {
        let preset = balancedHybrid
        #expect(!rules(preset).contains("H11"))
        #expect(PresetHallmarks.regionSets(preset.strength!, groups: PlanFixtures.groups, library: PlanFixtures.library)[.push] == 4)
        var thin = preset
        thin.strength?.base[0].sets = 3
        let found = PresetHallmarks.violations(thin, groups: PlanFixtures.groups, library: PlanFixtures.library).filter { $0.rule == "H11" }
        #expect(found.map(\.message) == ["Push: 3 sets a week (min 4)"])
        var foundational = thin
        foundational.level = .foundational
        #expect(!rules(foundational).contains("H11"), "foundational plans may go lighter")
        var racePrep = thin
        racePrep.anchor = .race
        #expect(!rules(racePrep).contains("H11"), "race-prep hybrids lift to support the race")
    }

    @Test func h11CountsSingleLegWorkTwiceAndPowerAsPulling() {
        var preset = balancedHybrid
        preset.strength?.base = [
            PresetStrengthItem(id: "split", day: 3, lift: "bulgarian-split-squat", sets: 3, reps: 8),
            PresetStrengthItem(id: "clean", day: 3, group: "group-power", sets: 3, reps: 3),
        ]
        let sets = PresetHallmarks.regionSets(preset.strength!, groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(sets[.legsFront] == 6 && sets[.legsBack] == 6)
        #expect(sets[.pull] == 3, "a clean pulls from the floor")
    }

    @Test func h12AdvisesShoulderHealthWorkAlongsideHeavyPressing() {
        var preset = balancedHybrid
        preset.strength?.base.append(PresetStrengthItem(id: "press", day: 3, lift: "seated-dumbbell-shoulder-press", sets: 3, reps: 8))
        let found = PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library)
        let h12 = found.first { $0.rule == "H12" }
        #expect(h12?.isAdvisory == true, "7 pressing sets and no cuff work: advised, not blocked")
        #expect(!found.contains { $0.rule == "H12" && !$0.isAdvisory })
        preset.strength?.base.append(PresetStrengthItem(id: "face", day: 3, lift: "face-pull", sets: 2, reps: 15))
        #expect(!rules(preset).contains("H12"))
        #expect(!rules(balancedHybrid).contains("H12"), "4 pressing sets is below the threshold")
    }

    @Test func h13HoldsEveryLiftDayToTheTimeCap() {
        var preset = balancedHybrid
        #expect(!rules(preset).contains("H13"), "no cap, no check")
        preset.sessionCapMinutes = 20
        // Day 0: 3 min + 8 straight sets × 2.25 min = 21 min.
        let found = PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library).filter { $0.rule == "H13" }
        #expect(found.map(\.message) == ["day 0: about 21 min of lifting (cap 20)", "day 3: about 21 min of lifting (cap 20)"])
        preset.strength?.base[0].notes = "A1"
        preset.strength?.base[1].notes = "A2"
        #expect(!found.isEmpty && PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library).filter { $0.rule == "H13" }.count == 1, "a superset brings day 0 under the cap")
    }

    @Test func everyBundledPresetPassesTheHallmarks() {
        for preset in PlanCatalog.bundled {
            let found = PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library).filter { !$0.isAdvisory }
            #expect(found.isEmpty, "\(preset.id): \(found)")
        }
    }
}
