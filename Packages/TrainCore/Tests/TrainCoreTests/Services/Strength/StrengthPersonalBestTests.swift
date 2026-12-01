//
//  StrengthPersonalBestTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthPersonalBest Tests

struct StrengthPersonalBestTests {

    private func record(
        _ value: Double?,
        _ metric: LiftMetric = .weight,
        _ measurement: LiftMeasurement? = .average,
        key: String = "bench"
    ) -> StrengthRecord {
        StrengthRecord(liftKey: key, value: value, metric: metric, measurement: measurement)
    }

    @Test func beatingThePreviousBestIsANewBest() {
        #expect(StrengthPersonalBest.isNewBest(record(190), previous: [record(185), record(150)]))
    }

    @Test func tyingOrFallingShortIsNot() {
        #expect(!StrengthPersonalBest.isNewBest(record(185), previous: [record(185)]))
        #expect(!StrengthPersonalBest.isNewBest(record(180), previous: [record(185)]))
    }

    @Test func aFirstValueIsNotABest() {
        #expect(!StrengthPersonalBest.isNewBest(record(185), previous: []))
        #expect(!StrengthPersonalBest.isNewBest(record(185), previous: [record(nil, .weight, nil)]),
                "done records have nothing to beat")
    }

    @Test func aDoneRecordIsNeverABest() {
        #expect(!StrengthPersonalBest.isNewBest(record(nil, .weight, nil), previous: [record(100)]))
    }

    @Test func onlyTheSameMeasurementCompetes() {
        let average = record(170, .weight, .average)
        #expect(StrengthPersonalBest.isNewBest(average, previous: [record(200, .weight, .max), record(160, .weight, .average)]))
        #expect(!StrengthPersonalBest.isNewBest(average, previous: [record(200, .weight, .max)]))
    }

    @Test func onlyTheSameLiftAndMetricCompete() {
        let bench = record(190)
        #expect(!StrengthPersonalBest.isNewBest(bench, previous: [record(100, key: "squat")]))
        #expect(!StrengthPersonalBest.isNewBest(bench, previous: [record(12, .reps, .average)]))
    }

    @Test func longerHoldsAreBestsForTime() {
        let plank = record(95, .time, nil, key: "plank")
        #expect(StrengthPersonalBest.isNewBest(plank, previous: [record(90, .time, nil, key: "plank")]))
    }

    @Test func theRecordItselfIsIgnored() {
        let saved = record(190)
        #expect(StrengthPersonalBest.isNewBest(saved, previous: [saved, record(185)]))
        #expect(!StrengthPersonalBest.isNewBest(saved, previous: [saved]))
    }

    @Test func registryFetchesALiftsRecordsIncludingUnsavedOnes() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let other = StrengthRecord(liftKey: "squat", value: 200)
        let newer = StrengthRecord(liftKey: "bench", date: Date(timeIntervalSince1970: 200), value: 185)
        let older = StrengthRecord(liftKey: "bench", date: Date(timeIntervalSince1970: 100), value: 175)
        [other, newer, older].forEach(context.insert)
        let fetched = StrengthLiftRegistry.records(forKey: "bench", in: context)
        #expect(fetched.map(\.value) == [175, 185], "only the lift's records, oldest first")
    }
}
