//
//  StrengthDayDropTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - StrengthDayDrop Tests

struct StrengthDayDropTests {

    private func card(_ name: String, day: Int = 1, order: Int = 0, library: String? = nil, group: String? = nil,
                      offloaded: Bool = false, key: String? = nil) -> StrengthExercise {
        let card = StrengthExercise(name: name, libraryExerciseID: library, muscleGroup: .chest, weekdayIndex: day,
                                    isOffloaded: offloaded, sortOrder: order, groupID: group)
        card.supersetGroup = key
        return card
    }

    @Test func onlyADropOnAnotherDayAsks() {
        let bench = card("Bench", day: 1)
        #expect(StrengthDayDrop.asks(bench, toDay: 4))
        #expect(!StrengthDayDrop.asks(bench, toDay: 1), "its own day just moves it to the end of the plan")
        let parked = card("Row", day: 2, offloaded: true)
        #expect(!StrengthDayDrop.asks(parked, toDay: 2), "an offloaded card dropped on its own day rejoins the plan")
    }

    @Test func duplicateIsOfferedOnlyWhereTheLiftOrGroupIsNew() {
        let bench = card("Bench", day: 1, library: "barbell-bench-press")
        let press = card("Chest Press", day: 1, order: 1, group: "group-chest-press")
        let thursdayBench = card("Bench", day: 4, library: "barbell-bench-press")
        let fridayPress = card("Chest Press", day: 5, group: "group-chest-press")
        let parkedOnSaturday = card("Bench", day: 6, library: "barbell-bench-press", offloaded: true)
        let all = [bench, press, thursdayBench, fridayPress, parkedOnSaturday]
        #expect(!StrengthDayDrop.canDuplicate(bench, toDay: 4, in: all), "Thursday already plans it")
        #expect(StrengthDayDrop.canDuplicate(bench, toDay: 5, in: all))
        #expect(!StrengthDayDrop.canDuplicate(press, toDay: 5, in: all), "a group matches by group")
        #expect(StrengthDayDrop.canDuplicate(bench, toDay: 6, in: all), "an offloaded copy isn't planned")
        #expect(!StrengthDayDrop.canDuplicate(bench, toDay: 1, in: all), "never onto its own day")
    }

    @Test func theTitleNamesTheCardAndDay() {
        #expect(StrengthDayDrop.title(card("Bench"), dayName: "Friday") == "Bench to Friday")
    }

    @Test func theMessageOffersBothChoices() {
        let bench = card("Bench", library: "barbell-bench-press")
        #expect(StrengthDayDrop.message(bench, toDay: 5, dayName: "Friday", in: [bench])
                == "Move it, or keep it here and add a copy to Friday.")
    }

    @Test func theMessageSaysWhyDuplicateIsMissing() {
        let bench = card("Bench", library: "barbell-bench-press")
        let friday = card("Bench", day: 5, library: "barbell-bench-press")
        #expect(StrengthDayDrop.message(bench, toDay: 5, dayName: "Friday", in: [bench, friday])
                == "Friday already plans Bench, so it can only move.")
    }

    @Test func theMessageNamesTheSupersetThatMovesAlong() {
        let bench = card("Bench", order: 0, library: "barbell-bench-press", key: "A")
        let row = card("Row", order: 1, library: "barbell-row", key: "A")
        let curl = card("Curl", order: 2, library: "barbell-curl")
        let message = StrengthDayDrop.message(bench, toDay: 5, dayName: "Friday", in: [bench, row, curl])
        #expect(message.hasPrefix("Move it, or keep it here and add a copy to Friday."))
        #expect(message.contains("superset with it (Row)"))
        #expect(!message.contains("Curl"), "only its partners")
    }
}
