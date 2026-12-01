//
//  WeekArrangerTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - WeekArranger Tests

struct WeekArrangerTests {

    private func cardio(_ pattern: String) -> [CardioDayClass] {
        pattern.map { $0 == "K" ? .key : $0 == "E" ? .easy : .rest }
    }

    private func loads(_ pattern: String) -> [LaneLoad] {
        pattern.map { $0 == "L" ? .lower : $0 == "U" ? .upper : .empty }
    }

    @Test func movesLegsOffTheDayBeforeAKeySession() throws {
        // Legs on Tuesday, key long run on Wednesday: one move fixes it.
        let proposal = try #require(WeekArranger.propose(
            loads: loads("--L----"), cardio: cardio("-E-K-E-"), pinned: [], strategy: .stack
        ))
        #expect(proposal.moves.count == 1)
        #expect(proposal.moves[0].from == 2)
        #expect([3, 1, 5].contains(proposal.moves[0].to), "stack on the key day or an easy day")
        #expect(proposal.costAfter < proposal.costBefore)
    }

    @Test func stackStrategyPrefersTheKeyDay() throws {
        let proposal = try #require(WeekArranger.propose(
            loads: loads("--L----"), cardio: cardio("---K---"), pinned: [], strategy: .stack
        ))
        #expect(proposal.moves == [.init(from: 2, to: 3)])
    }

    @Test func liftFreeKeepsLegsOffKeyDays() throws {
        let proposal = try #require(WeekArranger.propose(
            loads: loads("---L---"), cardio: cardio("-E-K-E-"), pinned: [], strategy: .liftFree
        ))
        #expect(proposal.moves.allSatisfy { $0.to != 3 && $0.to != 2 })
    }

    @Test func aWorkingWeekGetsNoProposal() {
        #expect(WeekArranger.propose(loads: loads("-L-U---"), cardio: cardio("-E-K---"), pinned: [], strategy: .stack) == nil)
        #expect(WeekArranger.propose(loads: loads("-------"), cardio: cardio("---K---"), pinned: [], strategy: .stack) == nil)
    }

    @Test func pinnedLanesNeverMove() {
        let proposal = WeekArranger.propose(loads: loads("--L----"), cardio: cardio("---K---"), pinned: [2], strategy: .stack)
        #expect(proposal == nil || proposal!.moves.allSatisfy { $0.from != 2 && $0.to != 2 })
    }

    @Test func applyMovesWholeLanesAndUndoRestoresThem() throws {
        let squat = StrengthExercise(name: "Squat", muscleGroup: .quads, weekdayIndex: 2)
        let parked = StrengthExercise(name: "Calf", muscleGroup: .calves, weekdayIndex: 2, isOffloaded: true)
        let bench = StrengthExercise(name: "Bench", muscleGroup: .chest, weekdayIndex: 5)
        let proposal = try #require(WeekArranger.propose(
            loads: loads("--L--U-"), cardio: cardio("---K-E-"), pinned: [], strategy: .stack
        ))
        let previous = WeekArranger.apply(proposal, to: [squat, parked, bench])
        #expect(squat.weekdayIndex == proposal.destination[2])
        #expect(parked.weekdayIndex == squat.weekdayIndex, "the lane moves intact")
        WeekArranger.undo(previous, cards: [squat, parked, bench])
        let days: [Int] = [squat.weekdayIndex, parked.weekdayIndex, bench.weekdayIndex]
        #expect(days == [2, 2, 5])
    }
}
