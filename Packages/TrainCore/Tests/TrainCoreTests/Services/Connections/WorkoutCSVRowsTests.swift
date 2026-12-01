//
//  WorkoutCSVRowsTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - WorkoutCSV.rows Tests

struct WorkoutCSVRowsTests {

    /// Builds a completed `Exercise` whose recorded metrics mirror the
    /// supplied values, so the row-matrix assertions hold.
    private func makeExercise(
        name: String = "Easy Run",
        type: ExerciseType = .easyRun,
        durationSeconds: Int = 1800,
        distanceMiles: Double = 3.0,
        notes: String = "",
        feeling: Int? = 4,
        perceivedExertion: Int? = 7,
        date: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) -> Exercise {
        Exercise(
            name: name,
            type: type,
            durationSeconds: durationSeconds,
            distanceMiles: distanceMiles,
            notes: notes,
            date: date,
            workout: Workout(
                durationSeconds: durationSeconds,
                distanceMiles: distanceMiles,
                notes: notes,
                feeling: feeling,
                perceivedExertion: perceivedExertion
            )
        )
    }

    @Test func emptyListProducesHeaderOnly() {
        let rows = WorkoutCSV.rows(exercises: [], unit: .miles)
        #expect(rows.count == 1)
        #expect(rows[0] == WorkoutCSV.headerColumns)
    }

    @Test func headerColumnsMatchCSVHeaderString() {
        let joined = WorkoutCSV.headerColumns.joined(separator: ",")
        #expect(joined == WorkoutCSV.header)
    }

    @Test func singleWorkoutProducesHeaderPlusOneRow() {
        let exercise = makeExercise(distanceMiles: 3.0)
        let rows = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        #expect(rows.count == 2)
        #expect(rows[0] == WorkoutCSV.headerColumns)
        // date, name, type, duration, distance, notes, feeling,
        // perceived_exertion, counts_toward_training, key_workout, source, id
        #expect(rows[1].count == 12)
        #expect(rows[1][10] == WorkoutSource.manual.rawValue)
        #expect(rows[1][11] == exercise.id.uuidString)
        #expect(rows[1][8] == "true")
        #expect(rows[1][9] == "false")
        #expect(rows[1][1] == "Easy Run")
        #expect(rows[1][2] == ExerciseType.easyRun.rawValue)
        #expect(rows[1][4] == "3.00")
        #expect(rows[1][6] == "4")
        #expect(rows[1][7] == "7")
    }

    @Test func headerEndsWithRatingsThenFlagsThenProvenance() {
        #expect(WorkoutCSV.headerColumns.suffix(6) == [
            "feeling", "perceived_exertion", "counts_toward_training", "key_workout", "source", "id"
        ])
    }

    @Test func unratedWorkoutEmitsBlankRatingColumns() {
        let exercise = makeExercise(feeling: nil, perceivedExertion: nil)
        let rows = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        #expect(rows[1][6] == "")
        #expect(rows[1][7] == "")
    }

    @Test func distanceConvertedToKilometersWhenRequested() {
        let exercise = makeExercise(distanceMiles: 1.0)
        let rowsMiles = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        let rowsKm = WorkoutCSV.rows(exercises: [exercise], unit: .kilometers)
        #expect(rowsMiles[1][4] == "1.00")
        #expect(rowsKm[1][4] == "1.61")
    }

    @Test func plannedOnlyExercisesAreOmittedFromRows() {
        let completed = makeExercise(name: "Done")
        let planned = Exercise(
            name: "Planned", type: .run, durationSeconds: 1800,
            distanceMiles: 3.0, date: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let rows = WorkoutCSV.rows(exercises: [completed, planned], unit: .miles)
        // Header + one completed row only.
        #expect(rows.count == 2)
        #expect(rows[1][1] == "Done")
    }

    @Test func sortedOldestFirstRegardlessOfInputOrder() {
        let cal = Calendar(identifier: .gregorian)
        let day1 = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let day2 = cal.date(from: DateComponents(year: 2026, month: 1, day: 2))!
        let day3 = cal.date(from: DateComponents(year: 2026, month: 1, day: 3))!
        let e1 = makeExercise(name: "first", date: day1)
        let e2 = makeExercise(name: "second", date: day2)
        let e3 = makeExercise(name: "third", date: day3)
        let rows = WorkoutCSV.rows(exercises: [e3, e1, e2], unit: .miles)
        #expect(rows[1][1] == "first")
        #expect(rows[2][1] == "second")
        #expect(rows[3][1] == "third")
    }

    @Test func notesAndCommasNotEscapedInRowsOutput() {
        // Sheets API takes raw strings — escaping is only for CSV. The
        // `rows` matrix must preserve original commas, quotes, newlines.
        let exercise = makeExercise(notes: "felt great, legs heavy\n\"interval 4\"")
        let rows = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        #expect(rows[1][5] == "felt great, legs heavy\n\"interval 4\"")
    }

    @Test func encodeStringStillProducesEscapedCSV() {
        // Refactor regression check: the CSV consumer still gets quoted
        // commas/quotes via `escape`, even though `rows` is now the
        // shared underlying producer.
        let exercise = makeExercise(notes: "comma, here")
        let csv = WorkoutCSV.encode(exercises: [exercise], unit: .miles)
        #expect(csv.contains("\"comma, here\""))
    }
}
