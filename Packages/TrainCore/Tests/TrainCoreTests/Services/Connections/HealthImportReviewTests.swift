//
//  HealthImportReviewTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - HealthImportReview

struct HealthImportReviewTests {

    private let date = Date(timeIntervalSince1970: 1_797_318_000)

    private func run(_ id: String, miles: Double = 6.2, seconds: Int = 3130, type: ExerciseType = .run) -> TrainingRecord.Cardio {
        TrainingRecord.Cardio(externalID: id, date: date, name: "Run", type: type, durationSeconds: seconds, distanceMiles: miles)
    }

    private func session(miles: Double = 6, seconds: Int = 3000, recorded: Bool = false) -> Exercise {
        Exercise(name: "Easy Run", type: .easyRun, durationSeconds: seconds, distanceMiles: miles, date: date,
                 workout: recorded ? Workout() : nil)
    }

    @Test func aPlainImportNeedsNoReview() {
        #expect(HealthImportReview.make(importing: [run("a")], fills: [:], hiding: [], sessions: [], metric: false) == nil)
    }

    @Test func aFillIsAnEditFromPlanToActuals() throws {
        let planned = session()
        let review = try #require(HealthImportReview.make(importing: [run("a")], fills: ["a": planned.id], hiding: [],
                                                          sessions: [planned], metric: false))
        #expect(review.sections.map(\.header) == [HealthImportReview.Header.fill])
        let line = try #require(review.sections.first?.lines.first)
        #expect(line.kind == .edit)
        #expect(line.text == "\(HealthImportReview.day(date)) · Easy Run")
        #expect(line.before == "plan 6.0 mi")
        #expect(line.after == "6.2 mi · 52:10")
        #expect(review.footer == nil)
        #expect(review.confirmTitle == "Import 1")
    }

    @Test func aDurationOnlyPlanShowsItsDuration() throws {
        let planned = session(miles: 0, seconds: 2700)
        let review = try #require(HealthImportReview.make(importing: [run("a", miles: 0)], fills: ["a": planned.id], hiding: [],
                                                          sessions: [planned], metric: false))
        let line = try #require(review.sections.first?.lines.first)
        #expect(line.before == "plan 45:00")
        #expect(line.after == "52:10")
    }

    @Test func aRecordedOrMissingSessionReadsAsANewWorkout() throws {
        let recorded = session(recorded: true)
        let review = try #require(HealthImportReview.make(
            importing: [run("a"), run("b")], fills: ["a": recorded.id, "b": UUID()],
            hiding: [run("c", type: .bike)], sessions: [recorded], metric: false
        ))
        #expect(review.sections.map(\.header) == [HealthImportReview.Header.add, HealthImportReview.Header.hide])
        #expect(review.sections[0].lines.count == 2)
        #expect(review.sections[0].lines.allSatisfy { $0.kind == .add })
    }

    @Test func hidingListsEachWorkoutAndNamesShowHidden() throws {
        let review = try #require(HealthImportReview.make(importing: [], fills: [:], hiding: [run("c", type: .bike)],
                                                          sessions: [], metric: false))
        #expect(review.sections.map(\.header) == [HealthImportReview.Header.hide])
        let line = try #require(review.sections.first?.lines.first)
        #expect(line.kind == .skip)
        #expect(line.text == "\(HealthImportReview.day(date)) · Bike · 6.2 mi · 52:10")
        #expect(review.footer == HealthImportReview.hiddenFooter)
        #expect(review.footer?.contains("Settings → Connections → Import from Apple Health") == true)
        #expect(review.footer?.contains("Show Hidden") == true)
        #expect(review.confirmTitle == "Hide 1")
    }

    @Test func allThreeSectionsInOrder() throws {
        let planned = session()
        let review = try #require(HealthImportReview.make(
            importing: [run("a"), run("b")], fills: ["a": planned.id],
            hiding: [run("c"), run("d")], sessions: [planned], metric: false
        ))
        #expect(review.sections.map(\.header) == [HealthImportReview.Header.fill, HealthImportReview.Header.add, HealthImportReview.Header.hide])
        #expect(review.confirmTitle == "Import 2 & Hide 2")
    }

    @Test func metricShowsKilometres() throws {
        let planned = session(miles: 6.21371)
        let review = try #require(HealthImportReview.make(importing: [run("a", miles: 6.21371)], fills: ["a": planned.id],
                                                          hiding: [], sessions: [planned], metric: true))
        #expect(review.sections.first?.lines.first?.before == "plan 10.0 km")
    }

    @Test func confirmTitles() {
        #expect(HealthImportReview.confirmTitle(importing: 3, hiding: 0) == "Import 3")
        #expect(HealthImportReview.confirmTitle(importing: 0, hiding: 2) == "Hide 2")
        #expect(HealthImportReview.confirmTitle(importing: 1, hiding: 4) == "Import 1 & Hide 4")
    }
}
