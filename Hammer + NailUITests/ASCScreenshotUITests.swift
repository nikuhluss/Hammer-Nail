import XCTest

/// Captures App Store screenshot scenes as XCTAttachments (lifetime: keepAlways).
/// Launch arg `-ASCScreenshots` seeds a demo save in an isolated directory (no effect on real saves).
/// Host script: `ci_scripts/capture_asc_screenshots.sh` exports attachments via xcresulttool.
final class ASCScreenshotUITests: XCTestCase {
    private let launchArgument = "-ASCScreenshots"
    private let scenes = [
        "01-main-hammering",
        "02-contractor-yard", // The Store tab. Name kept so uploads replace the old file.
        "03-customize",
        "04-blueprint-renovation", // The Houses tab. Names kept for the same reason.
        "05-renovated-celebration",
        "06-workshop-trophies",
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureAppStoreScreenshots() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["board.ready"].waitForExistence(timeout: 90), "The board never appeared")
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[0])

        openTab(app, "store")
        XCTAssertTrue(app.buttons["store.buy.apprentice"].waitForExistence(timeout: 8), "Store did not appear")
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[1])

        openTab(app, "more")
        let customize = app.buttons["customize.hammer"]
        scrollUntilHittable(customize, in: app)
        XCTAssertTrue(customize.waitForExistence(timeout: 5), "Customize button missing")
        customize.tap()
        XCTAssertTrue(app.buttons["Close customize"].waitForExistence(timeout: 5), "Customize Workshop did not appear")
        // Overlay starts at alpha 0; wait until the card is actually drawn.
        Thread.sleep(forTimeInterval: 1.2)
        capture(name: scenes[2])
        app.buttons["Close customize"].tap()
        Thread.sleep(forTimeInterval: 1)

        openTab(app, "houses")
        XCTAssertTrue(app.buttons["startNextHouse"].waitForExistence(timeout: 5), "Next house button missing")
        capture(name: scenes[3])

        startNextHouse(app)
        let done = app.staticTexts["HOUSE DONE!"]
        let stamp = app.descendants(matching: .any)["celebrationStamp"]
        XCTAssertTrue(
            done.waitForExistence(timeout: 12) || stamp.waitForExistence(timeout: 1),
            "HOUSE DONE! celebration missing"
        )
        // Let it finish dropping in. Screenshot runs hold it for 15 seconds.
        Thread.sleep(forTimeInterval: 0.6)
        capture(name: scenes[4])

        XCTAssertTrue(done.waitForNonExistence(timeout: 25), "Celebration never finished")

        openTab(app, "more")
        app.buttons["more.stats"].tap()
        let marks = app.buttons["stats.marks"]
        scrollUntilHittable(marks, in: app)
        XCTAssertTrue(marks.waitForExistence(timeout: 5), "Trophy shelf button missing")
        marks.tap()
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[5])
    }

    /// Extra shots of the other screens, kept out of the App Store set.
    @MainActor
    func testCaptureDesignSystemExtras() throws {
        let app = launch()
        openTab(app, "store")
        app.segmentedControls.buttons["Upgrades"].tap()
        Thread.sleep(forTimeInterval: 0.6)
        capture(name: "08-store-upgrades")
        openTab(app, "houses")
        capture(name: "07-houses")
        startNextHouse(app)
        XCTAssertTrue(app.staticTexts["HOUSE DONE!"].waitForNonExistence(timeout: 30), "Celebration never finished")
        capture(name: "08-new-house-build")
        openTab(app, "houses")
        capture(name: "09-new-house")
        openTab(app, "more")
        capture(name: "10-more")
        app.buttons["more.settings"].tap()
        XCTAssertTrue(app.staticTexts["Purchases"].waitForExistence(timeout: 8), "Settings did not appear")
        capture(name: "11-settings")

        // Welcome Back uses the celebration preview launch path.
        app.terminate()
        let welcome = XCUIApplication()
        welcome.launchArguments = ["-CelebrationBannerPreview=welcome"]
        welcome.launch()
        XCTAssertTrue(welcome.wait(for: .runningForeground, timeout: 20))
        let card = welcome.descendants(matching: .any)["welcomeBackCard"]
        XCTAssertTrue(card.waitForExistence(timeout: 8), "Welcome Back card missing")
        Thread.sleep(forTimeInterval: 1)
        capture(name: "12-welcome-back")
    }

    /// The real-money shelf. App Review needs a picture of every in-app purchase.
    /// Prices come from Shop.storekit, which the scheme loads.
    @MainActor
    func testCaptureSupplies() throws {
        let app = launch()
        openTab(app, "store")
        app.segmentedControls.buttons["Supplies"].tap()
        XCTAssertTrue(app.staticTexts["Pro Hammer"].waitForExistence(timeout: 30), "No products loaded")
        Thread.sleep(forTimeInterval: 1)
        for page in 1...6 {
            capture(name: "supplies-\(page)")
            app.tables.firstMatch.swipeUp(velocity: .slow)
            Thread.sleep(forTimeInterval: 1.2)
        }
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append(launchArgument)
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.buttons["tab.build"].waitForExistence(timeout: 20), "Tab bar missing after launch")
        Thread.sleep(forTimeInterval: 1)
        return app
    }

    @MainActor
    private func openTab(_ app: XCUIApplication, _ name: String) {
        let tab = app.buttons["tab.\(name)"]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "Tab \(name) missing")
        tab.tap()
        Thread.sleep(forTimeInterval: 0.8)
    }

    @MainActor
    private func startNextHouse(_ app: XCUIApplication) {
        app.buttons["startNextHouse"].tap()
        let build = app.alerts.buttons["Build"]
        XCTAssertTrue(build.waitForExistence(timeout: 5), "Confirmation missing")
        build.tap()
    }

    @MainActor
    private func isFullyOnScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame
        let screen = app.frame
        return frame.minY >= screen.minY + 8
            && frame.maxY <= screen.maxY - 8
            && frame.minX >= screen.minX
            && frame.maxX <= screen.maxX
            && element.isHittable
    }

    @MainActor
    private func scrollUntilHittable(_ element: XCUIElement, in app: XCUIApplication) {
        let scroller = app.scrollViews.firstMatch
        var swipes = 0
        while element.exists && !isFullyOnScreen(element, in: app) && swipes < 8 {
            if scroller.exists {
                scroller.swipeUp()
            } else {
                app.swipeUp()
            }
            Thread.sleep(forTimeInterval: 0.3)
            swipes += 1
        }
    }

    @MainActor
    private func capture(name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "\(name).png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
