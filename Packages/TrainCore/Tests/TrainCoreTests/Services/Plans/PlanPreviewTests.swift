//
//  PlanPreviewTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanPreview Tests

struct PlanPreviewTests {

    private func layout(_ preset: PlanPreset = PlanFixtures.hybrid) -> PlanLayout {
        PlanMaterializer.layout(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2),
                                library: PlanFixtures.library, groups: PlanFixtures.groups)
    }

    @Test func weekStartsCoverThePlanOrTheSteadyHorizon() {
        #expect(PlanPreview.weekStarts(layout()).count == PlanMaterializer.steadyHorizonWeeks)
        let race = layout(PlanFixtures.race)
        #expect(PlanPreview.weekStarts(race) == [PlanFixtures.monday, PlanFixtures.day(7), PlanFixtures.day(14)])
    }

    @Test func daysMixTheAthletesItemsWithThePlansAndNoteOverlaps() {
        // Hybrid fixture: easy run Wed (day 2), long run Sat (day 5, key); squat + rows Mon, RDL Thu.
        let mine = Exercise(name: "Club run", type: .run, durationSeconds: 3600, distanceMiles: 6, date: PlanFixtures.day(2))
        let myLift = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 1)
        let days = PlanPreview.week(starting: PlanFixtures.monday, layout: layout(), existing: [mine], board: [myLift],
                                    strategy: .stack, groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(days.count == 7)
        let wednesday = days[2]
        #expect(wednesday.existing.count == 1 && wednesday.proposed.count == 1)
        #expect(wednesday.notes.contains(PlanPreview.alreadyBusy))
        let monday = days[0]
        #expect(monday.existingLifts.map(\.name) == ["Bench"])
        #expect(Set(monday.proposedLifts.map(\.id)) == ["sq", "row"])
        #expect(days[4].notes.isEmpty, "nothing planned on Friday, so nothing to note")
    }

    @Test func placementNotesFlagLegsBeforeAKeyDay() {
        var preset = PlanFixtures.hybrid
        preset.strength?.base[2].day = 4 // RDL on Friday, before Saturday's key long run
        let days = PlanPreview.week(starting: PlanFixtures.monday, layout: layout(preset), existing: [], board: [],
                                    strategy: .stack, groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(days[4].notes == [PlacementRules.dayBeforeKey])
        #expect(days[0].notes.isEmpty)
    }

    @Test func busyDaysCountsOverlaps() {
        let mine = [
            Exercise(name: "A", type: .run, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(2)),
            Exercise(name: "B", type: .run, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(2)),
            Exercise(name: "C", type: .run, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(3)),
        ]
        #expect(PlanPreview.busyDays(layout(), existing: mine) == 1)
    }

    @Test func proposedSessionsDrawDashedDotsOnlyWhenAlone() {
        let ghost = layout().sessions[0]
        #expect(CalendarDayDot.style(for: [ghost]) == .proposed(ghost.type))
        let mine = Exercise(name: "A", type: .bike, durationSeconds: 0, distanceMiles: 3, date: ghost.date)
        #expect(CalendarDayDot.style(for: [ghost, mine]) == .solid(.bike))
        #expect(!mine.isProposed && ghost.isProposed)
    }

    @Test func libraryCopy() {
        #expect(PlanCopy.facts(PlanFixtures.race) == "3 weeks · 3 cardio a week")
        #expect(PlanCopy.facts(PlanFixtures.hybrid) == "Ongoing · 2 cardio + 2 lift days a week")
        #expect(PlanCopy.eventBadge(PlanFixtures.race) == "10K")
        #expect(PlanCopy.eventBadge(PlanFixtures.hybrid) == nil)
        var half = PlanFixtures.race
        half.event = .halfMarathon
        #expect(PlanCopy.eventBadge(half) == "Half")
        half.event = nil
        #expect(PlanCopy.eventBadge(half) == "Race")
    }
}
