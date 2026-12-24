//
//  UITestLaunch.swift
//  TrainCore
//
//  Launch-argument rules for the UI test harness.
//

import Foundation

/// What a UI test launch changes about the app, read from its launch
/// arguments.
public enum UITestLaunch {
    /// The argument that installs the in-memory store and fixtures.
    public static let seedArgument = "-uiTestSeed"
    /// Keeps animations on in a seeded launch, for a test that needs them.
    public static let animationsArgument = "-uiTestAnimations"

    /// Whether to turn UIKit animations off: on in every seeded UI test
    /// launch, so sheets, pushes and menus appear at once and tests don't
    /// wait out transitions, unless the test asks to keep them.
    /// - Parameter arguments: The process's launch arguments.
    /// - Returns: `true` for a seeded launch without `-uiTestAnimations`.
    public static func disablesAnimations(arguments: [String]) -> Bool {
        arguments.contains(seedArgument) && !arguments.contains(animationsArgument)
    }
}
