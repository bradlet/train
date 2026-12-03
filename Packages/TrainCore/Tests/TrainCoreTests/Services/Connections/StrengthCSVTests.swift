//
//  StrengthCSVTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Strength CSV

struct StrengthCSVTests {

    private func session(
        value: Double? = 225, metric: LiftMetric = .weight, measurement: LiftMeasurement? = .max,
        date: Date = Date(timeIntervalSince1970: 1_767_000_000)
    ) -> TrainingRecord.Strength {
        TrainingRecord.Strength(
            externalID: "rec-1", date: date, liftKey: "name:back squat", liftName: "Back Squat",
            muscleGroup: .quads, metric: metric, value: value, measurement: measurement,
            isLight: true, notes: "felt, good", countsTowardTraining: false
        )
    }

    @Test func rowsCarryEveryColumnInOrder() {
        let rows = StrengthCSV.rows(strength: [session()], metric: false)
        #expect(rows[0] == StrengthCSV.headerColumns)
        #expect(rows[1][1] == "Back Squat")
        #expect(rows[1][2] == "Quads")
        #expect(rows[1][3] == "weight")
        #expect(rows[1][4] == "225")
        #expect(rows[1][5] == "lb")
        #expect(rows[1][6] == "max")
        #expect(rows[1][7] == "true")
        #expect(rows[1][9] == "false")
        #expect(rows[1][10] == "name:back squat")
        #expect(rows[1][11] == "rec-1")
    }

    @Test func metricWritesKilograms() {
        let rows = StrengthCSV.rows(strength: [session(value: 220.462)], metric: true)
        #expect(rows[1][5] == "kg")
        #expect(rows[1][4] == "100")
    }

    @Test func rowsAreOldestFirst() {
        let later = session(date: Date(timeIntervalSince1970: 1_768_000_000))
        var earlier = session()
        earlier.liftName = "Early"
        let rows = StrengthCSV.rows(strength: [later, earlier], metric: false)
        #expect(rows[1][1] == "Early")
    }

    @Test func roundTripsEveryField() throws {
        for metric in [false, true] {
            let original = session()
            let parsed = try StrengthCSV.parse(StrengthCSV.encode(strength: [original], metric: metric))
            let back = try #require(parsed.records.first)
            #expect(back.liftKey == original.liftKey)
            #expect(back.liftName == original.liftName)
            #expect(back.muscleGroup == .quads)
            #expect(back.metric == .weight)
            #expect(abs((back.value ?? 0) - 225) < 0.05, "metric: \(metric)")
            #expect(back.measurement == .max)
            #expect(back.isLight)
            #expect(back.notes == "felt, good")
            #expect(!back.countsTowardTraining)
            #expect(back.externalID == "rec-1")
            #expect(Calendar.current.isDate(back.date, inSameDayAs: original.date))
        }
    }

    @Test func doneSessionRoundTripsAsNoValue() throws {
        let parsed = try StrengthCSV.parse(StrengthCSV.encode(strength: [session(value: nil, measurement: nil)], metric: false))
        #expect(parsed.records.first?.value == nil)
    }

    @Test func timeAndDistanceUnits() throws {
        let csv = """
        date,lift,metric,value,unit
        2026-01-02,Plank,time,1:30,s
        2026-01-02,Sled Push,distance,100,m
        2026-01-02,Farmer Carry,,50,yd
        """
        let records = try StrengthCSV.parse(csv).records
        #expect(records[0].value == 90)
        #expect(records[0].measurement == nil, "time has no measurement")
        #expect(abs((records[1].value ?? 0) - 100 / LiftMetric.metersPerMile) < 0.0001)
        #expect(records[2].metric == .distance, "a blank metric follows the unit")
    }

    @Test func handMadeFileUsesDefaults() throws {
        let record = try #require(try StrengthCSV.parse("Date,Lift,Value\n1/2/2026,Deadlift,315\n").records.first)
        #expect(record.liftKey == StrengthLiftKey.make(libraryID: nil, name: "Deadlift"))
        #expect(record.metric == .weight)
        #expect(record.value == 315, "a missing unit reads as lb")
        #expect(record.muscleGroup == .other)
        #expect(record.countsTowardTraining)
        #expect(record.externalID == nil)
    }

    @Test func invalidRowsAreSkippedWithReasons() throws {
        let csv = "date,lift,value\nsoon,Squat,100\n1/2/2026,,100\n1/2/2026,Squat,heavy\n1/2/2026,Squat,100\n"
        let result = try StrengthCSV.parse(csv)
        #expect(result.records.count == 1)
        #expect(result.skipped.map(\.line) == [2, 3, 4])
        #expect(result.skipped[0].reason.contains("date"))
        #expect(result.skipped[1].reason.contains("lift"))
        #expect(result.skipped[2].reason.contains("value"))
    }

    @Test func wholeFileErrors() {
        #expect(throws: WorkoutCSVError.empty) { try StrengthCSV.parse("  \n") }
        #expect(throws: WorkoutCSVError.missingHeader) { try StrengthCSV.parse("date,name\n1/2/2026,Run\n") }
    }

    @Test func parsingHelpers() {
        #expect(StrengthCSV.parseMeasurement("Last Set") == .lastSet)
        #expect(StrengthCSV.parseMeasurement("AVERAGE") == .average)
        #expect(StrengthCSV.parseMeasurement("best") == nil)
        #expect(StrengthCSV.parseMuscleGroup("full body") == .fullBody)
        #expect(StrengthCSV.parseValue("1:02:03") == 3723)
        #expect(StrengthCSV.parseValue("x:1") == nil)
        #expect(StrengthCSV.parseUnit("kgs")?.isMetric == true)
        #expect(StrengthCSV.parseUnit("furlong") == nil)
        #expect(StrengthCSV.formatNumber(61.25) == "61.25")
        #expect(StrengthCSV.formatNumber(61.5) == "61.5")
        #expect(StrengthCSV.unit(for: .reps, metric: true) == "reps")
    }

    @Test func kindDetectionReadsTheHeader() {
        #expect(TrainingCSVKind.detect("date,lift,value\n") == .strength)
        #expect(TrainingCSVKind.detect("date,name,type\n") == .cardio)
        #expect(TrainingCSVKind.detect("when,what\n") == .cardio, "legacy files are cardio")
        #expect(TrainingCSVKind.detect("\n\n") == nil)
    }

    @Test func repsSetsRoundTripAndOnlyRepsKeepThem() throws {
        var reps = session(value: 12, metric: .reps, measurement: .average)
        reps.sets = 3
        let parsed = try StrengthCSV.parse(StrengthCSV.encode(strength: [reps], metric: false))
        #expect(parsed.records.first?.sets == 3)
        #expect(parsed.records.first?.value == 12)

        let weightFile = "date,lift,metric,value,unit,sets\n1/5/2026,Squat,weight,225,lb,3\n"
        #expect(try StrengthCSV.parse(weightFile).records.first?.sets == nil, "sets belong to reps lifts")
        let oldFile = "date,lift,metric,value,unit\n1/5/2026,Pull-Up,reps,10,reps\n"
        #expect(try StrengthCSV.parse(oldFile).records.first?.sets == nil, "a missing column is no sets")
    }
}
