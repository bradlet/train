//
//  UITestFixtures+Health.swift
//  Train
//
//  Apple Health fixtures for UI tests: the import service the app injects
//  under `-uiTestSeed`, and a launch argument that simulates tapping a
//  new-workout notification (#37).
//

import Foundation
import HealthKit

extension UITestFixtures {

    /// Launch argument (with `-uiTestSeed`) that routes a new-workout
    /// notification for `healthNotifiedWorkoutID` at launch, exactly as a
    /// tapped notification does through `AppDelegate`.
    static let healthNotificationArgument = "-uiTestHealthNotification"

    /// The workout the simulated notification names: a 7.7 mi run, a
    /// distance the default `StubHealthKitImportService` never shows.
    static let healthNotifiedWorkoutID = "uitest-health-run"

    /// The Apple Health workouts a UI test sees. Deliberately different from
    /// the environment's default stub, so a sheet that falls back to the
    /// default service (the notification bug) shows the wrong list.
    static let healthWorkouts: [HealthKitWorkout] = {
        let now = Date()
        return [
            HealthKitWorkout(
                id: healthNotifiedWorkoutID,
                activityType: .running,
                startDate: now.addingTimeInterval(-3600),
                duration: 3900,
                distanceMiles: 7.7
            ),
            HealthKitWorkout(
                id: "uitest-health-ride",
                activityType: .cycling,
                startDate: now.addingTimeInterval(-2 * 86400),
                duration: 4500,
                distanceMiles: 21.3
            )
        ]
    }()

    /// The import service to inject under `-uiTestSeed`, which never touches
    /// HealthKit.
    static var healthImportService: HealthKitImportService {
        StubHealthKitImportService(fixtures: healthWorkouts)
    }

    /// Simulates a tapped new-workout notification when the launch asks for it.
    @MainActor
    static func routeHealthNotificationIfRequested() {
        let arguments = CommandLine.arguments
        guard arguments.contains("-uiTestSeed"), arguments.contains(healthNotificationArgument) else { return }
        HealthImportRouter.shared.route(workoutIDs: [healthNotifiedWorkoutID])
    }
}
