import XCTest

/// Plays the real game with everything moving. Screenshot runs freeze the board,
/// so only this test notices a crash or a hang in the 3D scene, the timers, or the shift report.
final class LiveBoardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-LiveBoard"]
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
            let back = app.buttons["Back to the Board"]
            XCTAssertTrue(back.waitForExistence(timeout: 10), "Shift report missing after coming back")
            back.tap()
            XCTAssertTrue(back.waitForNonExistence(timeout: 10), "Back to the Board did nothing")
        }
        XCTAssertEqual(app.state, .runningForeground, "The game crashed")
    }
}
