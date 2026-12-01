//
//  DoubleWeightTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Double+Weight Tests

struct DoubleWeightTests {

    @Test func imperialDisplayIsUnchanged() {
        #expect(185.0.toDisplayWeight(metric: false) == 185.0)
        #expect(185.0.fromDisplayWeight(metric: false) == 185.0)
    }

    @Test func metricConversionRoundTrips() {
        let pounds = 225.0
        let kg = pounds.toDisplayWeight(metric: true)
        #expect(abs(kg - 102.058) < 0.01)
        #expect(abs(kg.fromDisplayWeight(metric: true) - pounds) < 0.0001)
    }

    @Test func formattedWeightDropsDecimalForWholeNumbers() {
        #expect(185.0.formattedWeight(metric: false) == "185 lb")
    }

    @Test func formattedWeightShowsOneDecimalOtherwise() {
        #expect(185.0.formattedWeight(metric: true) == "83.9 kg")
    }
}
