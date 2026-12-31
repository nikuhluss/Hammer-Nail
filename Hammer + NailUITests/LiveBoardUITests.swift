import XCTest

/// Plays the real game with everything moving. Screenshot runs freeze the board,
/// so only this test notices a crash or a hang in the 3D scene, the timers, or the shift report.
final class LiveBoardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-LiveBoard"] + extra
        app.launch()
        return app
    }

    @MainActor
    func testShiftReportClosesAndTheBoardKeepsRunning() throws {
        let app = launch()
        let back = app.buttons["Back to the Board"]
        XCTAssertTrue(back.waitForExistence(timeout: 30), "Shift report missing")
        // Long enough for every worker to change task behind the card.
        Thread.sleep(forTimeInterval: 15)
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 10), "Back to the Board did nothing")

        let start = Date()
        while Date().timeIntervalSince(start) < 60 {
            for tab in ["store", "houses", "more", "build"] {
                app.buttons["tab.\(tab)"].tap()
                XCTAssertTrue(app.buttons["tab.\(tab)"].isSelected, "\(tab) did not open")
            }
            app.buttons["Hammer"].tap()
            Thread.sleep(forTimeInterval: 4)
            XCTAssertEqual(app.state, .runningForeground, "The game crashed")
        }
    }

    /// The first 3D frame can take seconds after an update. The buttons must not wait for it.
    /// The game times itself, because a UI test taps too slowly to catch the freeze.
    @MainActor
    func testNothingFreezesWhileTheBoardDrawsItsFirstFrame() throws {
        let app = launch(["-SlowFirstFrame"])
        let stall = app.staticTexts["board.longestStall"]
        XCTAssertTrue(stall.waitForExistence(timeout: 90), "The board never appeared")
        let seconds = try XCTUnwrap(Double(stall.label))
        print("error: NEW STARTUP longest freeze \(seconds)")
        XCTAssertLessThan(seconds, 5, "The game froze while the board was drawing")

        app.buttons["Back to the Board"].tap()
        app.buttons["Hammer"].tap()
        Thread.sleep(forTimeInterval: 1)
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = "board"
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// Temporary: the old startup under the same slow frame. Expected to fail.
    @MainActor
    func testComparisonOldStartup() throws {
        let app = launch(["-SlowFirstFrame", "-OldStartup"])
        let stall = app.staticTexts["board.longestStall"]
        XCTAssertTrue(stall.waitForExistence(timeout: 90), "The board never appeared")
        XCTFail("OLD STARTUP longest freeze \(stall.label)")
    }

    @MainActor
    func testShiftReportOpensTheStoreAfterComingBack() throws {
        let app = launch()
        let store = app.buttons["Open Store"]
        XCTAssertTrue(store.waitForExistence(timeout: 30), "Shift report missing")
        store.tap()
        XCTAssertTrue(app.buttons["store.buy.apprentice"].waitForExistence(timeout: 10), "Open Store did nothing")

        for _ in 0..<3 {
            XCUIDevice.shared.press(.home)
            Thread.sleep(forTimeInterval: 4)
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
            // A break this short pays without a card.
            app.buttons["tab.build"].tap()
            XCTAssertTrue(app.buttons["Hammer"].waitForExistence(timeout: 10), "Something is covering the board")
            app.buttons["Hammer"].tap()
        }
        XCTAssertEqual(app.state, .runningForeground, "The game crashed")
    }
}
