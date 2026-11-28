import XCTest

/// Walks through the main screens and saves screenshots for a design review.
/// Needs at least one session in the simulator. Set TEST_RUNNER_SCREENSHOT_OUTPUT=/some/folder to save them.
final class ScreenshotTests: XCTestCase {
    func testMainScreens() throws {
        let app = XCUIApplication()
        // A profile and watch placement as launch arguments skip onboarding (UserDefaults argument domain).
        app.launchArguments += [
            "-profile", "<\(hex(#"{"backhand":"twoHanded","playingHand":"right"}"#))>",
            "-watchPlacement", "<\(hex(#"{"crown":"right","wrist":"left"}"#))>",
        ]
        // Set TEST_RUNNER_SCREENSHOT_STYLE=dark for dark mode.
        let style = ProcessInfo.processInfo.environment["SCREENSHOT_STYLE"] ?? "light"
        app.launchArguments += ["-forceAppearance", style]
        do {
            app.launch()

            let row = app.cells.firstMatch
            guard row.waitForExistence(timeout: 10) else { throw XCTSkip("No sessions in the simulator") }
            save("list-\(style)")
            row.tap()
            XCTAssertTrue(app.buttons["Share session card"].waitForExistence(timeout: 10))
            sleep(2)  // Let the stroke analysis finish.
            save("detail-1-\(style)")
            app.swipeUp()
            save("detail-2-\(style)")
            app.swipeUp()
            save("detail-3-\(style)")

            app.swipeDown(); app.swipeDown()
            app.buttons["Share session card"].tap()
            sleep(2)
            save("share-\(style)")
            app.terminate()
        }
    }

    private func save(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let folder = ProcessInfo.processInfo.environment["SCREENSHOT_OUTPUT"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
        }
    }

    private func hex(_ string: String) -> String {
        string.utf8.map { String(format: "%02x", $0) }.joined()
    }
}
