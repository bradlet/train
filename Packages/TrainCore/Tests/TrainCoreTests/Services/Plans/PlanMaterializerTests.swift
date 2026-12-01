//
//  PlanMaterializerTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanMaterializer Tests

struct PlanMaterializerTests {

    private func params(start: Date = PlanFixtures.day(2), race: Date? = nil, longRun: Int? = nil, firstWeekday: Int = 2) -> PlanParameters {
        PlanParameters(startDate: start, raceDate: race, longRunWeekday: longRun, firstWeekday: firstWeekday)
    }

    @Test func raceAnchorCountsBackAndLandsTheRaceOnRaceDay() {
        // Race on Saturday 2026-12-19 (day 19), Monday weeks.
        let layout = PlanMaterializer.layout(PlanFixtures.race, parameters: params(race: PlanFixtures.day(19)), library: [:], groups: [:])
        #expect(layout.startDate == PlanFixtures.monday)
        #expect(layout.rotation == 6, "preset race is day 6 (Sunday); Saturday is day 5")
        let race = layout.sessions.last
        #expect(race?.type == .race)
        #expect(race?.date == PlanFixtures.day(19))
        #expect(layout.sessions.count == 7)
        #expect(layout.sessions.first?.week == 0)
    }

    @Test func startAnchorUsesTheWeekOfTheStartDate() {
        var preset = PlanFixtures.race
        preset.anchor = .start
        let layout = PlanMaterializer.layout(preset, parameters: params(start: PlanFixtures.day(10)), library: [:], groups: [:])
        #expect(layout.startDate == PlanFixtures.day(7))
        #expect(layout.rotation == 0)
        let first = layout.sessions.first
        #expect(first?.date == PlanFixtures.day(8) && first?.type == .easyRun)
        #expect(abs((first?.distanceMiles ?? 0) - 5 / 1.609344) < 0.0001)
        let tempo = layout.sessions.first { $0.type == .tempoRun }
        #expect(tempo?.durationSeconds == 1800 && tempo?.isKey == true && tempo?.notes == "20 min steady")
        #expect(tempo?.name == "Tempo Run", "name defaults to the type")
    }

    @Test func longRunDayRotatesTheWholeWeek() {
        var preset = PlanFixtures.race
        preset.anchor = .start
        // Long run is day 6 (Sunday in Monday weeks); ask for Saturday (weekday 6).
        let layout = PlanMaterializer.layout(preset, parameters: params(start: PlanFixtures.monday, longRun: 6), library: [:], groups: [:])
        #expect(layout.rotation == 6)
        let long = layout.sessions.first { $0.type == .longRun }
        #expect(long?.date == PlanFixtures.day(5))
        #expect(layout.sessions.first?.dayOffset == 0, "Tuesday easy run → Monday")
    }

    @Test func steadyPlansMaterialiseAHorizonAndCardsLandInLanes() {
        let layout = PlanMaterializer.layout(PlanFixtures.hybrid, parameters: params(start: PlanFixtures.monday), library: PlanFixtures.library, groups: PlanFixtures.groups)
        #expect(layout.sessions.count == 2 * PlanMaterializer.steadyHorizonWeeks)
        let squat = layout.cards.first { $0.id == "sq" }
        #expect(squat?.weekdayIndex == 1, "day 0 of a Monday week is Monday (lane 1)")
        #expect(squat?.name == PlanFixtures.library["back-squat"]?.name)
        #expect(squat?.sets == 3 && squat?.reps == 5)
        let row = layout.cards.first { $0.id == "row" }
        #expect(row?.groupID == "group-row" && row?.libraryExerciseID == nil)
        #expect(layout.cards.first { $0.id == "rdl" }?.weekdayIndex == 4)
    }

    @Test func weekdayIndexWrapsFromTheWeekStart() {
        #expect(PlanMaterializer.weekdayIndex(dayOffset: 0, firstWeekday: 1) == 0)
        #expect(PlanMaterializer.weekdayIndex(dayOffset: 6, firstWeekday: 2) == 0, "Monday weeks end on Sunday")
        #expect(PlanMaterializer.weekdayIndex(dayOffset: 2, firstWeekday: 7) == 1)
    }

    @Test func layoutIsDeterministic() {
        let a = PlanMaterializer.layout(PlanFixtures.hybrid, parameters: params(), library: PlanFixtures.library, groups: PlanFixtures.groups)
        let b = PlanMaterializer.layout(PlanFixtures.hybrid, parameters: params(), library: PlanFixtures.library, groups: PlanFixtures.groups)
        #expect(a == b, "preview and apply see the same layout")
    }
}
