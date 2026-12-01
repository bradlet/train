//
//  WorkoutCSVHeaderNameTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Cardio CSV by header name

struct WorkoutCSVHeaderNameTests {

    @Test func reorderedColumnsAreReadByName() throws {
        let csv = "distance,type,date,duration,name\n3.1,Run,2026-01-02,30m,Morning\n"
        let row = try #require(try WorkoutCSV.parse(csv).rows.first)
        #expect(row.name == "Morning")
        #expect(row.type == .run)
        #expect(row.durationSeconds == 1800)
        #expect(row.distance == 3.1)
    }

    @Test func missingOptionalColumnsTakeDefaultsAndUnknownOnesAreIgnored() throws {
        let csv = "date,type,shoe\n2026-01-02,Run,Pegasus\n"
        let row = try #require(try WorkoutCSV.parse(csv).rows.first)
        #expect(row.durationSeconds == 0)
        #expect(row.distance == 0)
        #expect(row.name == ExerciseType.run.rawValue, "a blank name takes the type's")
        #expect(row.countsTowardTraining)
        #expect(!row.isKeyWorkout)
        #expect(row.source == nil)
        #expect(row.id == nil)
    }

    @Test func legacyHeaderWithoutDateFallsBackToFixedOrder() throws {
        let csv = "when,what,kind,time,miles\n1/2/2026,Run,run,30m,3\n"
        let row = try #require(try WorkoutCSV.parse(csv).rows.first)
        #expect(row.name == "Run")
        #expect(row.distance == 3)
    }

    @Test func legacyFeltRatingAliasFeedsFeeling() throws {
        let csv = "date,name,type,duration,distance,felt_rating\n1/2/2026,Run,run,30m,3,9\n"
        #expect(try WorkoutCSV.parse(csv).rows.first?.feeling == 5, "clamped into 1–5")
    }

    @Test func sourceAndIDRoundTripThroughExport() throws {
        let exercise = Exercise(
            name: "Watch Run", type: .run, durationSeconds: 1800, distanceMiles: 3, date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3, source: WorkoutSource.appleHealth.rawValue, externalID: "HK-1")
        )
        let row = try #require(try WorkoutCSV.parse(WorkoutCSV.encode(exercises: [exercise], unit: .miles)).rows.first)
        #expect(row.source == WorkoutSource.appleHealth.rawValue)
        #expect(row.id == "HK-1")
        let record = WorkoutCSV.toRecord(row, unit: .miles)
        #expect(record.externalID == "HK-1")
        #expect(record.source == WorkoutSource.appleHealth.rawValue)
    }

    @Test func rowWithoutSourceImportsAsCSV() throws {
        let row = try #require(try WorkoutCSV.parse("date,type\n2026-01-02,Run\n").rows.first)
        #expect(WorkoutCSV.toRecord(row, unit: .miles).source == WorkoutSource.csv.rawValue)
        #expect(WorkoutCSV.toExercise(row, unit: .miles).workout?.source == WorkoutSource.csv.rawValue)
    }

    @Test func plannedOnlyExerciseEncodesNoRow() {
        let planned = Exercise(name: "Plan", type: .run, durationSeconds: 1800, distanceMiles: 3, date: Date())
        #expect(WorkoutCSV.encodeRow(exercise: planned, unit: .miles) == "")
    }
}
