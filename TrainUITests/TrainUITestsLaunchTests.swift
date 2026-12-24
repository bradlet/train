//
//  TrainUITestsLaunchTests.swift
//  TrainUITests
//
//  Created by Bradley on 4/4/26.
//

import XCTest

final class TrainUITestsLaunchTests: XCTestCase {

    /// Runs once. Running for each UI configuration rotates the simulator
    /// and leaves it in landscape, which breaks every test class after this one.
    override class var runsForEachTargetApplicationUIConfiguration: Bool {
        false
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunch() throws {
        let app = XCUIApplication()
        app.launch()

        // Insert steps here to perform after app launch but before taking a screenshot,
        // such as logging into a test account or navigating somewhere in the app
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Launch Screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
