//
//  DoubleDistanceTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Double+Distance Tests

struct DoubleDistanceTests {

    @Test func formattedDistanceMiles() {
        let distance = 5.25
        let formatted = distance.formattedDistance(metric: false)
        #expect(formatted == "5.25 mi")
    }

    @Test func formattedDistanceKilometers() {
        let distance = 5.0 // 5 miles
        let formatted = distance.formattedDistance(metric: true)
        // 5 * 1.60934 = 8.0467
        #expect(formatted == "8.05 km")
    }

    @Test func formattedDistanceKeepsQuarterMiles() {
        #expect(0.25.formattedDistance(metric: false) == "0.25 mi")
        #expect(3.75.formattedDistance(metric: false) == "3.75 mi")
        #expect(13.1.formattedDistance(metric: false) == "13.1 mi")
    }

    @Test func formattedDistanceNumberShowsOneOrTwoDecimals() {
        #expect(5.0.formattedDistanceNumber == "5.0")
        #expect(0.0.formattedDistanceNumber == "0.0")
        #expect(3.1.formattedDistanceNumber == "3.1")
        #expect(3.25.formattedDistanceNumber == "3.25")
        // Imports with more precision round to the nearest hundredth…
        #expect(6.2137.formattedDistanceNumber == "6.21")
        // …and a value that rounds onto a tenth drops the trailing zero.
        #expect(3.104.formattedDistanceNumber == "3.1")
        #expect(4.996.formattedDistanceNumber == "5.0")
    }

    @Test func formattedDistanceTotalRoundsToOneDecimal() {
        #expect(79.45.formattedDistanceTotal(metric: false) == "79.5 mi")
        #expect(79.44.formattedDistanceTotal(metric: false) == "79.4 mi")
        #expect(0.25.formattedDistanceTotal(metric: false) == "0.3 mi")
        #expect(100.0.formattedDistanceTotal(metric: false) == "100.0 mi")
        // 5 mi = 8.0467 km
        #expect(5.0.formattedDistanceTotal(metric: true) == "8.0 km")
    }

    @Test func distanceEntryFormatShowsOneOrTwoDecimals() {
        let format = Double.distanceEntryFormat.locale(Locale(identifier: "en_US_POSIX"))
        #expect(3.0.formatted(format) == "3.0")
        #expect(3.25.formatted(format) == "3.25")
        #expect(3.5.formatted(format) == "3.5")
    }

    @Test func toDisplayDistanceMiles() {
        let miles = 3.5
        #expect(miles.toDisplayDistance(metric: false) == 3.5)
    }

    @Test func toDisplayDistanceMetric() {
        let miles = 1.0
        let km = miles.toDisplayDistance(metric: true)
        // Should be approximately 1.60934
        #expect(km > 1.609 && km < 1.610)
    }

    @Test func formattedDurationMinutesOnly() {
        let formatted = Double(2700).formattedDuration // 45 minutes
        #expect(formatted == "45:00")
    }

    @Test func formattedDurationWithHours() {
        let formatted = Double(5400).formattedDuration // 1h 30m
        #expect(formatted == "1:30:00")
    }

    @Test func formattedDurationWithSeconds() {
        let formatted = Double(125).formattedDuration // 2m 5s
        #expect(formatted == "2:05")
    }

    @Test func intFormattedDuration() {
        let formatted = 3661.formattedDuration // 1h 1m 1s
        #expect(formatted == "1:01:01")
    }
}
