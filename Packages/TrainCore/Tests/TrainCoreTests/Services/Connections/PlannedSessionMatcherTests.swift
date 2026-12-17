//
//  PlannedSessionMatcherTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlannedSessionMatcher

struct PlannedSessionMatcherTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-12-15 07:00 UTC plus an offset in hours.
    private func day(_ hours: Double = 0) -> Date {
        Date(timeIntervalSince1970: 1_797_318_000 + hours * 3600)
    }

    private func planned(_ type: ExerciseType = .run, miles: Double = 6, seconds: Int = 3000, at date: Date? = nil, recorded: Bool = false) -> Exercise {
        Exercise(name: "Planned", type: type, durationSeconds: seconds, distanceMiles: miles,
                 date: date ?? day(), workout: recorded ? Workout() : nil)
    }

    private func imported(_ id: String? = "hk", type: ExerciseType = .run, miles: Double = 6, seconds: Int = 3000, at date: Date? = nil) -> TrainingRecord.Cardio {
        TrainingRecord.Cardio(externalID: id, date: date ?? day(2), name: "Import", type: type,
                              durationSeconds: seconds, distanceMiles: miles)
    }

    @Test func matchesTheSameDayOnly() {
        let today = planned()
        let tomorrow = planned(at: day(24))
        let result = PlannedSessionMatcher.candidates(for: imported(), in: [tomorrow, today], calendar: calendar)
        #expect(result.map(\.id) == [today.id])
    }

    @Test func matchesTheSameFamilyOnly() {
        let ride = planned(.bike)
        let easy = planned(.easyRun)
        let result = PlannedSessionMatcher.candidates(for: imported(type: .run), in: [ride, easy], calendar: calendar)
        #expect(result.map(\.id) == [easy.id])
    }

    @Test func prefersTheExactType() {
        let trail = planned(.easyRun, miles: 6)
        let run = planned(.run, miles: 10)
        let result = PlannedSessionMatcher.candidates(for: imported(type: .run, miles: 6), in: [trail, run], calendar: calendar)
        #expect(result.map(\.id) == [run.id, trail.id])
    }

    @Test func closestDistanceThenDurationBreakTies() {
        let far = planned(miles: 10)
        let near = planned(miles: 5)
        let sameDistanceLong = planned(miles: 6, seconds: 6000)
        let sameDistanceClose = planned(miles: 6, seconds: 3100)
        let result = PlannedSessionMatcher.candidates(for: imported(miles: 6, seconds: 3000),
                                                      in: [far, near, sameDistanceLong, sameDistanceClose], calendar: calendar)
        #expect(result.map(\.id) == [sameDistanceClose.id, sameDistanceLong.id, near.id, far.id])
    }

    @Test func skipsRecordedSessions() {
        let done = planned(recorded: true)
        #expect(PlannedSessionMatcher.candidates(for: imported(), in: [done], calendar: calendar).isEmpty)
    }

    @Test func suggestGivesEachSessionToOneImport() {
        let session = planned()
        let first = imported("a", at: day(1))
        let second = imported("b", at: day(3))
        let fills = PlannedSessionMatcher.suggest([second, first], sessions: [session], calendar: calendar)
        #expect(fills == ["a": session.id])
    }

    @Test func suggestPairsTwoImportsWithTwoSessions() {
        let easy = planned(miles: 4)
        let long = planned(miles: 10)
        let fills = PlannedSessionMatcher.suggest(
            [imported("a", miles: 10, at: day(1)), imported("b", miles: 4, at: day(5))],
            sessions: [easy, long], calendar: calendar
        )
        #expect(fills == ["a": long.id, "b": easy.id])
    }

    @Test func suggestSkipsImportsWithoutAnIDOrACandidate() {
        let session = planned()
        let fills = PlannedSessionMatcher.suggest([imported(nil), imported("ride", type: .bike)], sessions: [session], calendar: calendar)
        #expect(fills.isEmpty)
    }

    @Test func emptyInputsSuggestNothing() {
        #expect(PlannedSessionMatcher.suggest([], sessions: [planned()], calendar: calendar).isEmpty)
        #expect(PlannedSessionMatcher.suggest([imported()], sessions: [], calendar: calendar).isEmpty)
    }
}
