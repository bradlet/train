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
        #expect(race.level == .foundational && race.anchor == .race && !race.isSteady)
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
        #expect(PlanLevel.foundational < .building && PlanLevel.building < .challenging)
        #expect(PlanLevel.challenging.displayName == "Challenging")
    }

    @Test func catalogSortsAndFilters() {
        let presets = PlanCatalog.sorted([PlanFixtures.hybrid, PlanFixtures.race])
        #expect(presets.map(\.id) == ["fixture-race", "fixture-hybrid"], "endurance before hybrid")
        #expect(PlanCatalog.filter(presets, categories: [.hybrid], level: nil).map(\.id) == ["fixture-hybrid"])
        #expect(PlanCatalog.filter(presets, categories: [], level: .foundational).map(\.id) == ["fixture-race"])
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

    @Test func phaseScopedItemsDecodeAndAnswerQuestions() {
        let plan = PlanFixtures.phased
        let base = plan.strength!.base
        #expect(plan.hasPhaseChanges)
        #expect(!PlanFixtures.hybrid.hasPhaseChanges)
        #expect(plan.phaseIndex(forWeek: 0) == 0 && plan.phaseIndex(forWeek: 3) == 1 && plan.phaseIndex(forWeek: 4) == nil)
        #expect(PlanFixtures.hybrid.phaseIndex(forWeek: 40) == 0, "a steady plan is always in its one phase")
        #expect(base[0].runs(inPhase: 0) && base[0].runs(inPhase: 1) && base[0].runs(inPhase: nil))
        #expect(!base[1].runs(inPhase: 0) && base[1].runs(inPhase: 1))
        #expect(base[0].change(inPhase: 1) == PresetPhaseChange(phase: 1, sets: 5, reps: 5))
        #expect(base[0].change(inPhase: 0) == nil && base[0].change(inPhase: nil) == nil)
        #expect(PresetValidator.problems(plan, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs, mode: .custom).isEmpty)
    }

    @Test func validatorChecksPhaseScopedItems() {
        var plan = PlanFixtures.phased
        plan.strength?.base[0].phaseChanges = [PresetPhaseChange(phase: 1, sets: 5), PresetPhaseChange(phase: 1, sets: 4, reps: 4), PresetPhaseChange(phase: 7, sets: 1, reps: 1)]
        plan.strength?.base[1].phases = []
        plan.strength?.base[2].phases = [0, 3]
        let problems = PresetValidator.problems(plan, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs, mode: .custom)
        #expect(problems.contains("sq: a phase's sets and reps go together"))
        #expect(problems.contains("sq: changes a phase twice"))
        #expect(problems.contains("sq: changes a phase the plan doesn't have"))
        #expect(problems.contains("dl: runs in no phase"))
        #expect(problems.contains("press: names a phase the plan doesn't have"))

        var steady = PlanFixtures.hybrid
        steady.strength?.base[0].phases = [0]
        #expect(PresetValidator.problems(steady, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs)
            .contains("sq: a repeating plan has no phases to change"))
    }

    @Test func everyBundledPresetIsValid() {
        for preset in PlanCatalog.bundled {
            let problems = PresetValidator.problems(preset, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs)
            #expect(problems.isEmpty, "\(preset.id): \(problems)")
        }
    }

    @Test func legacyLevelsDecodeAsTheNewNames() throws {
        let decode = { (raw: String) in try JSONDecoder().decode(PlanLevel.self, from: Data("\"\(raw)\"".utf8)) }
        #expect(try decode("novice") == .foundational)
        #expect(try decode("intermediate") == .building)
        #expect(try decode("advanced") == .challenging)
        #expect(try decode("Building") == .building)
        #expect(throws: DecodingError.self) { try decode("elite") }
        #expect(try String(decoding: JSONEncoder().encode(PlanLevel.challenging), as: UTF8.self) == "\"challenging\"")
    }

    @Test func levelsDescribeThePlan() {
        for level in PlanLevel.allCases { #expect(!level.summary.isEmpty) }
        #expect(PlanLevel.foundational.displayName == "Foundational")
    }

    @Test func aSnapshotAppliedBeforeTheRenameStillDecodes() throws {
        let legacy = PlanFixtures.raceJSON.replacingOccurrences(of: "\"level\":\"foundational\"", with: "\"level\":\"novice\"")
        #expect(legacy.contains("\"novice\""))
        let preset = try JSONDecoder().decode(PlanPreset.self, from: Data(legacy.utf8))
        #expect(preset.level == .foundational)
    }

    // MARK: Events

    @Test func eventsDecodeLabelAndOrderByDistance() throws {
        let decode = { (raw: String) in try JSONDecoder().decode(PlanEvent.self, from: Data("\"\(raw)\"".utf8)) }
        #expect(try decode("5k") == .fiveK)
        #expect(try decode("half-marathon") == .halfMarathon)
        #expect(try decode("marathon") == .marathon)
        #expect(PlanEvent.halfMarathon.displayName == "Half Marathon")
        #expect(PlanEvent.halfMarathon.shortName == "Half")
        #expect(PlanEvent.tenK.shortName == "10K")
        #expect(PlanEvent.allCases.sorted() == [.fiveK, .tenK, .halfMarathon, .marathon])
        #expect(abs(PlanEvent.marathon.raceMiles - 26.219) < 0.01)
    }

    @Test func eventLabelNamesRacePlansOnly() {
        #expect(PlanFixtures.race.eventLabel == "10K")
        #expect(PlanFixtures.race.isEventPlan)
        var unnamed = PlanFixtures.race
        unnamed.event = nil
        #expect(unnamed.eventLabel == "Race", "a custom race plan still reads as race prep")
        #expect(PlanFixtures.hybrid.eventLabel == nil)
        #expect(!PlanFixtures.hybrid.isEventPlan)
    }

    @Test func aSnapshotWithoutAnEventStillDecodes() throws {
        let legacy = PlanFixtures.raceJSON.replacingOccurrences(of: "\"event\":\"10k\",", with: "")
        #expect(!legacy.contains("event"))
        let preset = try JSONDecoder().decode(PlanPreset.self, from: Data(legacy.utf8))
        #expect(preset.event == nil)
        #expect(preset.isEventPlan)
    }

    @Test func validatorChecksEvents() {
        var unnamed = PlanFixtures.race
        unnamed.event = nil
        #expect(PresetValidator.problems(unnamed, libraryIDs: [], groupIDs: []).contains("a race plan needs an event"))
        #expect(!PresetValidator.problems(unnamed, libraryIDs: [], groupIDs: [], mode: .custom).contains("a race plan needs an event"),
                "the athlete's own race plan may leave it out")

        var wrongDistance = PlanFixtures.race
        wrongDistance.event = .halfMarathon
        #expect(PresetValidator.problems(wrongDistance, libraryIDs: [], groupIDs: []).contains { $0.contains("not a Half Marathon") })

        var noRace = PlanFixtures.race
        noRace.cardio?.weeks[2].sessions.removeLast()
        #expect(PresetValidator.problems(noRace, libraryIDs: [], groupIDs: []).contains("the final week has no 10K race"))

        var steadyEvent = PlanFixtures.hybrid
        steadyEvent.event = .fiveK
        #expect(PresetValidator.problems(steadyEvent, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs).contains("an event needs a race anchor"))
    }

    @Test func filterCanShowRacePrepOnly() {
        let presets = [PlanFixtures.race, PlanFixtures.hybrid]
        #expect(PlanCatalog.filter(presets, categories: [], level: nil, raceOnly: true).map(\.id) == ["fixture-race"])
        #expect(PlanCatalog.filter(presets, categories: [], level: nil).count == 2)
        #expect(PlanCatalog.filter(presets, categories: [.hybrid], level: nil, raceOnly: true).isEmpty)
    }
}
