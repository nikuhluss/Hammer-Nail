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
        "04-blueprint-renovation",
        "05-renovated-celebration",
        "06-workshop-trophies",
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureAppStoreScreenshots() throws {
        let app = launch()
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

        openRenovationConfirm(app)
        let confirmCTA = renovationConfirmButton(app)
        XCTAssertTrue(confirmCTA.waitForExistence(timeout: 4), "Renovate CTA missing on confirm screen")
        scrollUntilHittable(confirmCTA, in: app)
        Thread.sleep(forTimeInterval: 0.8)
        capture(name: scenes[3])

        completeRenovationForCelebration(app)
        let renovated = app.staticTexts["RENOVATED!"]
        let stamp = app.descendants(matching: .any)["celebrationStamp"]
        XCTAssertTrue(
            renovated.waitForExistence(timeout: 12) || stamp.waitForExistence(timeout: 1),
            "RENOVATED! celebration missing"
        )
        // Let it finish dropping in. Screenshot runs hold it for 15 seconds.
        Thread.sleep(forTimeInterval: 0.6)
        capture(name: scenes[4])

        // Wait out the flourish, then leave the Blueprint tree it plays over.
        XCTAssertTrue(renovated.waitForNonExistence(timeout: 25), "Celebration never finished")
        app.buttons["closeSkillTree"].tap()
        Thread.sleep(forTimeInterval: 1)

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
        openTab(app, "renovate")
        capture(name: "07-renovate")
        let tree = app.buttons["openSkillTree"]
        scrollUntilHittable(tree, in: app)
        tree.tap()
        XCTAssertTrue(app.buttons["closeSkillTree"].waitForExistence(timeout: 5), "Blueprint tree did not appear")
        Thread.sleep(forTimeInterval: 1)
        capture(name: "09-blueprint-tree")
        app.buttons["closeSkillTree"].tap()
        Thread.sleep(forTimeInterval: 1)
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
    private func openRenovationConfirm(_ app: XCUIApplication) {
        openTab(app, "build")
        openTab(app, "renovate")
        let review = app.buttons["renovationReviewButton"]
        XCTAssertTrue(review.waitForExistence(timeout: 5), "Renovation button missing")
        // The Renovate tab keeps its scroll position, so come back to the top first.
        for _ in 0..<3 where !review.isHittable { app.scrollViews.firstMatch.swipeDown() }
        review.tap()
        let screen = app.descendants(matching: .any)["renovationConfirmScreen"]
        XCTAssertTrue(screen.waitForExistence(timeout: 8), "Renovation confirm screen missing")
    }

    @MainActor
    private func renovationConfirmButton(_ app: XCUIApplication) -> XCUIElement {
        let byID = app.buttons["renovationConfirmButton"]
        if byID.exists { return byID }
        return app.buttons["Renovate"]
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
    private func completeRenovationForCelebration(_ app: XCUIApplication) {
        let cta = renovationConfirmButton(app)
        XCTAssertTrue(cta.waitForExistence(timeout: 4), "Renovate CTA missing")
        scrollUntilHittable(cta, in: app)
        cta.tap()

        let alertCTA = app.alerts.buttons["Renovate"]
        XCTAssertTrue(alertCTA.waitForExistence(timeout: 5), "Second renovation confirmation missing")
        alertCTA.tap()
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
