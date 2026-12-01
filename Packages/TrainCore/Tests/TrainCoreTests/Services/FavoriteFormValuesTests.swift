//
//  FavoriteFormValuesTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - FavoriteFormValues Tests

struct FavoriteFormValuesTests {

    @Test func splitsDurationIntoWheelParts() {
        let values = FavoriteFormValues(durationSeconds: 3725)
        #expect(values.hours == 1)
        #expect(values.minutes == 2)
        #expect(values.seconds == 5)
    }

    @Test func durationSecondsCombinesWheelParts() {
        #expect(FavoriteFormValues.durationSeconds(hours: 1, minutes: 2, seconds: 5) == 3725)
    }

    @Test func zeroOrNegativeDistanceIsNil() {
        #expect(FavoriteFormValues(displayDistance: 0).displayDistance == nil)
        #expect(FavoriteFormValues(displayDistance: -1).displayDistance == nil)
        #expect(FavoriteFormValues(displayDistance: nil).distanceMiles(metric: false) == 0)
    }

    @Test func readsFavoriteInImperialUnits() {
        let favorite = FavoriteWorkout(
            name: "Loop", type: .easyRun, distanceMiles: 5, durationSeconds: 2700, countsTowardTraining: false
        )
        let values = FavoriteFormValues(favorite, metric: false)
        #expect(values.name == "Loop")
        #expect(values.type == .easyRun)
        #expect(values.displayDistance == 5)
        #expect(values.durationSeconds == 2700)
        #expect(!values.countsTowardTraining)
    }

    @Test func readsFavoriteInMetricUnitsAndRoundTrips() throws {
        let favorite = FavoriteWorkout(name: "Loop", distanceMiles: 5)
        let values = FavoriteFormValues(favorite, metric: true)
        let km = try #require(values.displayDistance)
        #expect(abs(km - 8.0467) < 0.001)
        #expect(abs(values.distanceMiles(metric: true) - 5) < 0.0001)
    }

    @Test func favoriteWithoutDistanceReadsAsNil() {
        let values = FavoriteFormValues(FavoriteWorkout(name: "Swim", type: .swim), metric: false)
        #expect(values.displayDistance == nil)
    }

    @Test func plannedFirstPrefersPlannedTargets() {
        let values = FavoriteFormValues.plannedFirst(
            name: "Tempo", type: .tempoRun,
            plannedDurationSeconds: 2400, plannedDisplayDistance: 5,
            actualDurationSeconds: 2500, actualDisplayDistance: 5.2,
            countsTowardTraining: true
        )
        #expect(values.durationSeconds == 2400)
        #expect(values.displayDistance == 5)
        #expect(values.name == "Tempo")
        #expect(values.type == .tempoRun)
    }

    @Test func plannedFirstFallsBackToActualsPerField() {
        let values = FavoriteFormValues.plannedFirst(
            name: "Ride", type: .bike,
            plannedDurationSeconds: 0, plannedDisplayDistance: 20,
            actualDurationSeconds: 3600, actualDisplayDistance: 21,
            countsTowardTraining: false
        )
        #expect(values.durationSeconds == 3600)
        #expect(values.displayDistance == 20)
        #expect(!values.countsTowardTraining)

        let noPlannedDistance = FavoriteFormValues.plannedFirst(
            name: "Ride", type: .bike,
            plannedDurationSeconds: 3000, plannedDisplayDistance: nil,
            actualDurationSeconds: 3600, actualDisplayDistance: 21,
            countsTowardTraining: true
        )
        #expect(noPlannedDistance.durationSeconds == 3000)
        #expect(noPlannedDistance.displayDistance == 21)
    }
}
