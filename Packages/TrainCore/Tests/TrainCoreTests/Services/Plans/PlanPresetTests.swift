//
//  PlanPresetTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanPreset & Catalog Tests

struct PlanPresetTests {

    @Test func fixturesDecodeAndAnswerQuestions() {
        let race = PlanFixtures.race
        #expect(race.level == .novice && race.anchor == .race && !race.isSteady)
        #expect(race.phase(forWeek: 0)?.name == .build)
        #expect(race.phase(forWeek: 2)?.name == .taper)
        #expect(race.isLightWeek(1) && !race.isLightWeek(0))
        #expect(abs(race.cardioMiles(forWeek: 0) - 15 / 1.609344) < 0.0001, "km converted to miles")
        #expect(race.cardioMinutes(forWeek: 0) == 30, "only time-only sessions count as minutes")
        #expect(race.sessionsPerWeek.cardio == 3 && race.sessionsPerWeek.strengthDays == 0)
        let hybrid = PlanFixtures.hybrid
        #expect(hybrid.isSteady)
        #expect(hybrid.cardioSessions(forWeek: 7).count == 2, "steady weeks cycle")
        #expect(hybrid.phase(forWeek: 40)?.name == .steady)
        #expect(hybrid.strengthRule(for: .peak) == .maintain)
        #expect(hybrid.strengthRule(for: .base) == .full)
        #expect(hybrid.sessionsPerWeek.strengthDays == 2)
    }

    @Test func levelsOrder() {
        #expect(PlanLevel.novice < .intermediate && PlanLevel.intermediate < .advanced)
        #expect(PlanLevel.advanced.displayName == "Advanced")
    }

    @Test func catalogSortsAndFilters() {
        let presets = PlanCatalog.sorted([PlanFixtures.hybrid, PlanFixtures.race])
        #expect(presets.map(\.id) == ["fixture-race", "fixture-hybrid"], "endurance before hybrid")
        #expect(PlanCatalog.filter(presets, categories: [.hybrid], level: nil).map(\.id) == ["fixture-hybrid"])
        #expect(PlanCatalog.filter(presets, categories: [], level: .novice).map(\.id) == ["fixture-race"])
        #expect(PlanCatalog.categories(for: .cardio) == [.endurance, .hybrid])
        #expect(PlanCatalog.categories(for: .strength) == [.strength, .hybrid])
        #expect(PlanCatalog.preset(id: "fixture-hybrid", in: presets)?.name == "Fixture Hybrid")
    }

    @Test func fixturesAreValid() {
        #expect(PresetValidator.problems(PlanFixtures.race, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs).isEmpty)
        #expect(PresetValidator.problems(PlanFixtures.hybrid, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs).isEmpty)
    }

    @Test func categoryFollowsDisciplines() {
        #expect(PlanFixtures.race.category == .endurance)
        #expect(PlanFixtures.hybrid.category == .hybrid)
        var strength = PlanFixtures.hybrid
        strength.disciplines = [.strength]
        #expect(strength.category == .strength)
    }

    @Test func personaLineHidesBlankAndLegacyValues() {
        var preset = PlanFixtures.race
        #expect(preset.personaLine == "Novice runners racing a first 10K.")
        preset.persona = " "
        #expect(preset.personaLine == nil)
        // Snapshots applied before the persona line stored the category word.
        preset.persona = "endurance"
        #expect(preset.personaLine == nil)
    }

    @Test func everyBundledPresetHasAPersonaLine() {
        for preset in PlanCatalog.bundled {
            #expect(preset.personaLine != nil, "\(preset.id)")
        }
    }

    @Test func validatorCatchesStructuralMistakes() {
        var broken = PlanFixtures.race
        broken.prerequisites = []
        broken.phases = [PlanPhase(name: .build, weeks: [1, 1])]
        broken.lightWeeks = [9]
        broken.cardio?.weeks[0].sessions.append(PresetCardioSession(day: 7, type: "Jog"))
        broken.persona = "  "
        let problems = PresetValidator.problems(broken, libraryIDs: [], groupIDs: [])
        #expect(problems.contains("no prerequisites"))
        #expect(problems.contains("phases don't cover 3 weeks"))
        #expect(problems.contains("light week 9 is outside the plan"))
        #expect(problems.contains("week 1 day 7: day out of range"))
        #expect(problems.contains("week 1 day 7: unknown type Jog"))
        #expect(problems.contains("week 1 day 7: no distance or duration"))
        #expect(problems.contains("no persona line"))

        var strength = PlanFixtures.hybrid
        strength.strength?.base.append(PresetStrengthItem(id: "sq", day: 1, lift: "nope", sets: 3))
        let strengthProblems = PresetValidator.problems(strength, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs)
        #expect(strengthProblems.contains("duplicate strength item ids"))
        #expect(strengthProblems.contains("sq: unknown lift nope"))
        #expect(strengthProblems.contains("sq: sets and reps go together"))
    }

    @Test func everyBundledPresetIsValid() {
        for preset in PlanCatalog.bundled {
            let problems = PresetValidator.problems(preset, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs)
            #expect(problems.isEmpty, "\(preset.id): \(problems)")
        }
    }
}
