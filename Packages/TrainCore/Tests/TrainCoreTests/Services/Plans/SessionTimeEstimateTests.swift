//
//  SessionTimeEstimateTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - SessionTimeEstimate Tests

struct SessionTimeEstimateTests {

    private func item(_ id: String, day: Int = 1, sets: Int = 3, notes: String? = nil) -> PresetStrengthItem {
        PresetStrengthItem(id: id, day: day, lift: "lateral-raise", sets: sets, reps: 10, notes: notes)
    }

    @Test func readsSupersetLabelsFromNotes() {
        #expect(SessionTimeEstimate.pairLabel(item("a", notes: "A1: superset with the row"))! == ("A", "1"))
        #expect(SessionTimeEstimate.pairLabel(item("b", notes: "B2"))! == ("B", "2"))
        #expect(SessionTimeEstimate.pairLabel(item("c", notes: "A3: no such slot")) == nil)
        #expect(SessionTimeEstimate.pairLabel(item("d", notes: "After the tempo run")) == nil)
        #expect(SessionTimeEstimate.pairLabel(item("e", notes: "A1x")) == nil, "a word, not a label")
        #expect(SessionTimeEstimate.pairLabel(item("f")) == nil)
    }

    @Test func noItemsTakeNoTime() {
        #expect(SessionTimeEstimate.minutes([]) == 0)
    }

    @Test func straightSetsRestAfterEverySet() {
        // 3 min warm-up + 3 × (45 s + 90 s).
        #expect(SessionTimeEstimate.minutes([item("a")]) == 3 + 3 * 135.0 / 60)
    }

    @Test func aSupersetPairRestsOncePerRound() {
        let paired = SessionTimeEstimate.minutes([item("a", notes: "A1"), item("b", notes: "A2")])
        let straight = SessionTimeEstimate.minutes([item("a"), item("b")])
        // 3 min + 3 rounds × (2 × 45 + 15 + 75) s.
        #expect(paired == 3 + 3 * 180.0 / 60)
        #expect(paired < straight, "pairing saves time")
        let lonely = SessionTimeEstimate.minutes([item("a", notes: "A1"), item("b", notes: "B2")])
        #expect(lonely == straight, "labels of different pairs don't pair")
    }

    @Test func groupsMinutesByDay() {
        let strength = PresetStrength(base: [item("a", day: 1), item("b", day: 3), item("c", day: 3)])
        let byDay = SessionTimeEstimate.byDay(strength)
        #expect(Set(byDay.keys) == [1, 3])
        #expect(byDay[3]! > byDay[1]!)
    }
}
