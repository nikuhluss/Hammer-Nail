import XCTest

/// Captures App Store screenshot scenes as XCTAttachments (lifetime: keepAlways).
/// Launch arg `-ASCScreenshots` seeds a demo save in an isolated directory (no effect on real saves).
/// Host script: `ci_scripts/capture_asc_screenshots.sh` exports attachments via xcresulttool.
final class ASCScreenshotUITests: XCTestCase {
    private let launchArgument = "-ASCScreenshots"
    private let scenes = [
        "01-main-hammering",
        "02-contractor-yard",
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
        let app = XCUIApplication()
        app.launchArguments.append(launchArgument)
        app.launch()

        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.buttons["Menu"].waitForExistence(timeout: 20), "Menu button missing after launch")
        Thread.sleep(forTimeInterval: 1)

        capture(name: scenes[0])

        openMenu(app)
        tapMenuOption(app, title: "Contractor Yard")
        XCTAssertTrue(
            app.navigationBars["Contractor Yard"].waitForExistence(timeout: 8)
                || app.staticTexts["Contractor Yard"].waitForExistence(timeout: 2),
            "Contractor Yard did not appear"
        )
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[1])
        dismissSheet(app)

        openMenu(app)
        tapMenuOption(app, title: "Customize Workshop")
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[2])
        dismissCustomize(app)

        openRenovationConfirm(app)
        let confirmScreen = app.descendants(matching: .any)["renovationConfirmScreen"]
        XCTAssertTrue(confirmScreen.waitForExistence(timeout: 8), "Renovation confirm screen missing")
        XCTAssertTrue(
            app.buttons["Renovate & build faster"].waitForExistence(timeout: 4)
                || app.buttons["renovationConfirmButton"].waitForExistence(timeout: 1),
            "Renovate CTA missing on confirm screen"
        )
        Thread.sleep(forTimeInterval: 0.8)
        capture(name: scenes[3])

        completeRenovationForCelebration(app)
        let renovated = app.staticTexts["RENOVATED!"]
        XCTAssertTrue(renovated.waitForExistence(timeout: 6), "RENOVATED! celebration missing")
        // Major flourish holds ~3.6s; capture while the stamp is still on screen.
        Thread.sleep(forTimeInterval: 0.6)
        capture(name: scenes[4])

        // Wait out the flourish so the Yard sheet can close cleanly.
        Thread.sleep(forTimeInterval: 3.2)
        dismissSheet(app)

        openMenu(app)
        tapMenuOption(app, title: "Workshop Trophy Shelf")
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[5])
        dismissSheet(app)
    }

    @MainActor
    private func openRenovationConfirm(_ app: XCUIApplication) {
        openMenu(app)
        tapMenuOption(app, title: "Contractor Yard")
        Thread.sleep(forTimeInterval: 1)

        let jobsTab = app.segmentedControls.buttons["Jobs"]
        XCTAssertTrue(jobsTab.waitForExistence(timeout: 5), "Jobs tab missing")
        jobsTab.tap()
        Thread.sleep(forTimeInterval: 0.8)

        let reviewBySpoken = app.buttons[
            "Open Blueprint Renovation. See what you gain, what resets, and what you keep."
        ]
        let reviewByTitle = app.buttons["Review"]
        var found = reviewBySpoken.waitForExistence(timeout: 2) || reviewByTitle.waitForExistence(timeout: 1)
        var swipes = 0
        while !found && swipes < 14 {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.35)
            found = reviewBySpoken.exists || reviewByTitle.exists
            swipes += 1
        }
        XCTAssertTrue(found, "Blueprint Renovation Review button not found on Jobs tab")

        let review = reviewBySpoken.exists ? reviewBySpoken : reviewByTitle
        XCTAssertTrue(review.isHittable || review.waitForExistence(timeout: 2))
        review.tap()
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor
    private func completeRenovationForCelebration(_ app: XCUIApplication) {
        let cta = app.buttons["Renovate & build faster"].exists
            ? app.buttons["Renovate & build faster"]
            : app.buttons["renovationConfirmButton"]
        XCTAssertTrue(cta.waitForExistence(timeout: 4), "Renovate CTA missing")
        cta.tap()

        let alertCTA = app.alerts.buttons["Renovate & build faster"]
        XCTAssertTrue(alertCTA.waitForExistence(timeout: 5), "Second renovation confirmation missing")
        alertCTA.tap()
    }

    @MainActor
    private func openMenu(_ app: XCUIApplication) {
        let menu = app.buttons["Menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "Menu button missing")
        menu.tap()
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor
    private func tapMenuOption(_ app: XCUIApplication, title: String) {
        let button = app.buttons[title]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Menu option \(title) missing")
        button.tap()
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor
    private func dismissSheet(_ app: XCUIApplication) {
        if app.buttons["Close"].waitForExistence(timeout: 1) {
            app.buttons["Close"].tap()
        } else if app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 1) {
            let navButton = app.navigationBars.buttons.element(boundBy: 0)
            if navButton.isHittable { navButton.tap() }
        } else {
            app.swipeDown()
        }
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor
    private func dismissCustomize(_ app: XCUIApplication) {
        let close = app.buttons["Close customize"]
        if close.waitForExistence(timeout: 2) {
            close.tap()
        } else {
            dismissSheet(app)
        }
        Thread.sleep(forTimeInterval: 1)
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
