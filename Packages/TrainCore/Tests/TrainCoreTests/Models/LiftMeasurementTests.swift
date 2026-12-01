//
//  LiftMeasurementTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - LiftMeasurement Tests

struct LiftMeasurementTests {

    @Test func hasAllFiveMeasurementsWithStableRawValues() {
        #expect(LiftMeasurement.allCases.map(\.rawValue) == ["max", "average", "firstSet", "lastSet", "min"])
    }

    @Test func labelsAreNeutralAcrossWeightAndReps() {
        for measurement in LiftMeasurement.allCases {
            #expect(!measurement.shortLabel.isEmpty)
            #expect(!measurement.displayName.lowercased().contains("weight"))
        }
        #expect(LiftMeasurement.average.shortLabel == "Avg")
        #expect(LiftMeasurement.firstSet.displayName == "First Set")
    }

    @Test func codableRoundTrip() throws {
        for measurement in LiftMeasurement.allCases {
            let data = try JSONEncoder().encode(measurement)
            #expect(try JSONDecoder().decode(LiftMeasurement.self, from: data) == measurement)
        }
    }
}
