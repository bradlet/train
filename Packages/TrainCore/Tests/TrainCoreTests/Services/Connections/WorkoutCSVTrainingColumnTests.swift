//
//  WorkoutCSVTrainingColumnTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - CSV counts_toward_training Tests

struct WorkoutCSVTrainingColumnTests {

    @Test func exportWritesTheColumn() {
        let excluded = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(),
                                countsTowardTraining: false, workout: Workout(durationSeconds: 1800, distanceMiles: 2))
        #expect(WorkoutCSV.headerColumns.contains("counts_toward_training"))
        #expect(WorkoutCSV.encodeRow(exercise: excluded, unit: .miles)
            .hasSuffix(",false,false,Manual,\(excluded.id.uuidString)"), "not training, not key, then provenance")
    }

    @Test func roundTripKeepsTheFlag() throws {
        let excluded = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(),
                                countsTowardTraining: false, workout: Workout(durationSeconds: 1800, distanceMiles: 2))
        let counted = Exercise(name: "Run", type: .run, durationSeconds: 1800, distanceMiles: 3, date: Date(),
                               workout: Workout(durationSeconds: 1800, distanceMiles: 3))
        let csv = WorkoutCSV.encode(exercises: [excluded, counted], unit: .miles)
        let rows = try WorkoutCSV.parse(csv).rows
        let imported = rows.map { WorkoutCSV.toExercise($0, unit: .miles) }
        #expect(Set(imported.map(\.countsTowardTraining)) == [true, false])
        #expect(imported.first { $0.type == .walk }?.countsTowardTraining == false)
    }

    @Test func aMissingOrBlankColumnCounts() throws {
        let old = "date,name,type,duration,distance\n1/2/2026,Run,run,30m,3\n"
        #expect(try WorkoutCSV.parse(old).rows.first?.countsTowardTraining == true)
        let blank = "h\n1/2/2026,Run,run,30m,3,,,,\n"
        #expect(try WorkoutCSV.parse(blank).rows.first?.countsTowardTraining == true)
    }

    @Test func countsParsingIsLenient() {
        #expect(!WorkoutCSV.parseCounts("false"))
        #expect(!WorkoutCSV.parseCounts(" No "))
        #expect(!WorkoutCSV.parseCounts("0"))
        #expect(WorkoutCSV.parseCounts("TRUE"))
        #expect(WorkoutCSV.parseCounts("yes"))
        #expect(WorkoutCSV.parseCounts(""))
    }
}
