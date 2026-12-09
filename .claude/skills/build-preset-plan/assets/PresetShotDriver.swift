// TEMPORARY screenshot driver for the build-preset-plan skill. Never commit it.
// Copy to TrainUITests/ZZPresetShotDriver.swift, fill in PRESET_IDS and OUT_DIR, run
//   xcodebuild test -scheme Train -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
//     -only-testing:"TrainUITests/ZZPresetShotDriver"
// then read the PNGs and delete the file again.
import XCTest

final class ZZPresetShotDriver: XCTestCase {
    /// The presets to open, by id.
    private let presetIDs = ["PRESET_ID"]
    /// Where screenshots go: the session scratchpad.
    private let outDir = "OUT_DIR"

    @MainActor
    func testShoot() {
        for id in presetIDs {
            let app = XCUIApplication()
            app.launchArguments.append("-uiTestSeed")
            app.launch()
            app.tabBars.buttons["Cardio"].tap()
            let plans = app.buttons["cardio.plans"]
            XCTAssertTrue(plans.waitForExistence(timeout: 5), "Cardio → Plan offers Training Plans")
            plans.tap()
            // The library is lazy: scroll until the card is built.
            let card = app.buttons["plans.card.\(id)"]
            for _ in 0..<12 where !card.waitForExistence(timeout: 1) { app.swipeUp() }
            XCTAssertTrue(card.exists, "the library lists \(id)")
            save("\(id)-0-card")
            card.tap()
            sleep(1)
            // Promo, fit lists, prerequisites, weekly-distance chart, strength week, calendar preview.
            for step in 1...6 {
                save("\(id)-\(step)")
                app.swipeUp()
                sleep(1)
            }
            app.terminate()
        }
    }

    private func save(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(outDir)/\(name).png"))
    }
}
