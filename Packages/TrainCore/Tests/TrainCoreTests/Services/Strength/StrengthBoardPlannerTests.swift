//
//  StrengthBoardPlannerTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthBoardPlanner Tests

struct StrengthBoardPlannerTests {

    /// Builds a board exercise in a specific lane position.
    private func exercise(_ name: String, day: Int, offloaded: Bool = false, order: Int) -> StrengthExercise {
        StrengthExercise(name: name, weekdayIndex: day, isOffloaded: offloaded, sortOrder: order)
    }

    @Test func laneFiltersAndSortsByOrder() {
        let a = exercise("A", day: 1, order: 1)
        let b = exercise("B", day: 1, order: 0)
        let other = exercise("C", day: 2, order: 0)
        let offloaded = exercise("D", day: 1, offloaded: true, order: 0)
        let lane = StrengthBoardPlanner.lane([a, b, other, offloaded], day: 1, offloaded: false)
        #expect(lane.map(\.name) == ["B", "A"])
    }

    @Test func nextSortOrderAppendsAfterLast() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 1, order: 1)
        #expect(StrengthBoardPlanner.nextSortOrder([a, b], day: 1, offloaded: false) == 2)
        #expect(StrengthBoardPlanner.nextSortOrder([a, b], day: 4, offloaded: false) == 0)
    }

    @Test func reorderWithinLaneInsertsBeforeTarget() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 1, order: 1)
        let c = exercise("C", day: 1, order: 2)
        let all = [a, b, c]
        // Move C before A: expect C, A, B
        StrengthBoardPlanner.move(c, toDay: 1, offloaded: false, before: a, in: all)
        let lane = StrengthBoardPlanner.lane(all, day: 1, offloaded: false)
        #expect(lane.map(\.name) == ["C", "A", "B"])
        #expect(lane.map(\.sortOrder) == [0, 1, 2])
    }

    @Test func moveWithoutTargetAppendsAtEnd() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 1, order: 1)
        let all = [a, b]
        StrengthBoardPlanner.move(a, toDay: 1, offloaded: false, before: nil, in: all)
        let lane = StrengthBoardPlanner.lane(all, day: 1, offloaded: false)
        #expect(lane.map(\.name) == ["B", "A"])
    }

    @Test func moveAcrossDaysUpdatesWeekdayIndex() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 3, order: 0)
        let all = [a, b]
        StrengthBoardPlanner.move(a, toDay: 3, offloaded: false, before: b, in: all)
        #expect(a.weekdayIndex == 3)
        let lane = StrengthBoardPlanner.lane(all, day: 3, offloaded: false)
        #expect(lane.map(\.name) == ["A", "B"])
        #expect(StrengthBoardPlanner.lane(all, day: 1, offloaded: false).isEmpty)
    }

    @Test func moveToOffloadedSectionSetsFlag() {
        let a = exercise("A", day: 2, order: 0)
        let held = exercise("H", day: 2, offloaded: true, order: 0)
        let all = [a, held]
        StrengthBoardPlanner.move(a, toDay: 2, offloaded: true, before: nil, in: all)
        #expect(a.isOffloaded == true)
        let lane = StrengthBoardPlanner.lane(all, day: 2, offloaded: true)
        #expect(lane.map(\.name) == ["H", "A"])
        #expect(StrengthBoardPlanner.lane(all, day: 2, offloaded: false).isEmpty)
    }

    @Test func moveBackToActiveFromOffloaded() {
        let a = exercise("A", day: 2, offloaded: true, order: 0)
        let all = [a]
        StrengthBoardPlanner.move(a, toDay: 2, offloaded: false, before: nil, in: all)
        #expect(a.isOffloaded == false)
        #expect(StrengthBoardPlanner.lane(all, day: 2, offloaded: false).map(\.name) == ["A"])
    }
}
