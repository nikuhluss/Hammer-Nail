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

        openShopHub(app)
        XCTAssertTrue(
            app.navigationBars["Shop"].waitForExistence(timeout: 8)
                || app.segmentedControls.buttons["Yard"].waitForExistence(timeout: 2),
            "Shop hub did not appear"
        )
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[1])
        dismissSheet(app)

        openMenu(app)
        tapMenuOption(app, title: "Customize Workshop")
        XCTAssertTrue(
            app.buttons["Close customize"].waitForExistence(timeout: 5)
                || app.staticTexts["Customize Workshop"].waitForExistence(timeout: 1),
            "Customize Workshop did not appear"
        )
        // Overlay starts at alpha 0; wait until the card is actually drawn.
        Thread.sleep(forTimeInterval: 1.2)
        capture(name: scenes[2])
        dismissCustomize(app)

        openRenovationConfirm(app)
        let confirmScreen = app.descendants(matching: .any)["renovationConfirmScreen"]
        XCTAssertTrue(confirmScreen.waitForExistence(timeout: 8), "Renovation confirm screen missing")
        let confirmCTA = renovationConfirmButton(app)
        XCTAssertTrue(confirmCTA.waitForExistence(timeout: 4), "Renovate CTA missing on confirm screen")
        // The KEEP/RESET card is taller than the phone viewport; scroll so the new CTA is in frame.
        if app.scrollViews.element.exists {
            app.scrollViews.element.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        scrollUntilHittable(confirmCTA, in: app)
        Thread.sleep(forTimeInterval: 0.8)
        capture(name: scenes[3])

        completeRenovationForCelebration(app)
        let renovated = app.staticTexts["RENOVATED!"]
        let stamp = app.descendants(matching: .any)["celebrationStamp"]
        XCTAssertTrue(
            renovated.waitForExistence(timeout: 6) || stamp.waitForExistence(timeout: 1),
            "RENOVATED! celebration missing"
        )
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

    /// Simplified UX docs shots — HUD nail tab, Shop cards, Progress, renovation, large numbers.
    @MainActor
    func testCaptureSimplifiedUXScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments.append(launchArgument)
        app.launch()

        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.buttons["Menu"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["nailShopTab"].waitForExistence(timeout: 8), "Nail Shop tab missing")
        Thread.sleep(forTimeInterval: 1)
        capture(name: "01-hud-nail-tab")

        openShopHub(app)
        XCTAssertTrue(
            app.navigationBars["Shop"].waitForExistence(timeout: 8)
                || app.segmentedControls.buttons["Yard"].waitForExistence(timeout: 2),
            "Shop hub missing"
        )
        // Prefer Perks so the wallet shows coin + blueprint chips (no "Spend" wording).
        let perks = app.segmentedControls.buttons["Perks"]
        if perks.waitForExistence(timeout: 2), perks.isHittable {
            perks.tap()
            Thread.sleep(forTimeInterval: 0.4)
        }
        Thread.sleep(forTimeInterval: 1)
        capture(name: "02-shop-yard-cards")
        dismissSheet(app)

        openMenu(app)
        tapMenuOption(app, title: "Progress")
        XCTAssertTrue(
            app.navigationBars["Progress"].waitForExistence(timeout: 8)
                || app.staticTexts["Totals"].waitForExistence(timeout: 2),
            "Progress screen missing"
        )
        Thread.sleep(forTimeInterval: 1)
        capture(name: "03-progress")
        // Same pane shows short large numbers (62M nails / 185K bucks from demo seed).
        capture(name: "05-large-numbers")
        dismissSheet(app)

        openRenovationConfirm(app)
        let confirmScreen = app.descendants(matching: .any)["renovationConfirmScreen"]
        XCTAssertTrue(confirmScreen.waitForExistence(timeout: 8), "Renovation confirm missing")
        // Capture the top: pitch + before/after Blueprints numbers (not the scrolled keep list).
        Thread.sleep(forTimeInterval: 0.8)
        capture(name: "04-blueprints-renovation")
        dismissSheet(app)
    }

    /// Extra design-system shots (menu, Settings, Welcome Back) — kept out of the ASC scene set.
    @MainActor
    func testCaptureDesignSystemExtras() throws {
        let app = XCUIApplication()
        app.launchArguments.append(launchArgument)
        app.launch()

        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.buttons["Menu"].waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 1)

        openMenu(app)
        capture(name: "09-menu")
        tapMenuOption(app, title: "Jobsite Settings")
        XCTAssertTrue(
            app.navigationBars["Jobsite Settings"].waitForExistence(timeout: 8)
                || app.staticTexts["Purchases"].waitForExistence(timeout: 2),
            "Jobsite Settings did not appear"
        )
        // Scroll to Purchases / About so the professional section order is visible.
        if app.scrollViews.element.exists {
            app.scrollViews.element.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
            app.scrollViews.element.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        capture(name: "07-settings-about")
        dismissSheet(app)

        // Welcome Back uses the celebration preview launch path.
        app.terminate()
        let welcome = XCUIApplication()
        welcome.launchArguments = ["-CelebrationBannerPreview=welcome"]
        welcome.launch()
        XCTAssertTrue(welcome.wait(for: .runningForeground, timeout: 20))
        let card = welcome.descendants(matching: .any)["welcomeBackCard"]
        XCTAssertTrue(
            card.waitForExistence(timeout: 8)
                || welcome.staticTexts["While You Were Away"].waitForExistence(timeout: 2),
            "Welcome Back card missing"
        )
        Thread.sleep(forTimeInterval: 1)
        capture(name: "08-welcome-back")
    }

    @MainActor
    private func openShopHub(_ app: XCUIApplication) {
        let nail = app.buttons["nailShopTab"]
        if nail.waitForExistence(timeout: 4) {
            nail.tap()
            return
        }
        // Fallback: accessibility label.
        let shop = app.buttons["Shop"]
        XCTAssertTrue(shop.waitForExistence(timeout: 4), "Nail Shop tab missing")
        shop.tap()
    }

    @MainActor
    private func openRenovationConfirm(_ app: XCUIApplication) {
        openShopHub(app)
        Thread.sleep(forTimeInterval: 1)

        let jobsTab = app.segmentedControls.buttons["Jobs"]
        XCTAssertTrue(jobsTab.waitForExistence(timeout: 5), "Jobs tab missing")
        jobsTab.tap()
        Thread.sleep(forTimeInterval: 0.8)

        let table = app.tables.element
        XCTAssertTrue(table.waitForExistence(timeout: 5), "Yard jobs table missing")
        var swipes = 0
        var review = renovationReviewButton(app)
        while !(review.exists && review.isHittable) && swipes < 16 {
            table.swipeUp()
            Thread.sleep(forTimeInterval: 0.35)
            review = renovationReviewButton(app)
            swipes += 1
        }
        XCTAssertTrue(
            review.waitForExistence(timeout: 2) && review.isHittable,
            "Blueprint Renovation Review button not found on Jobs tab"
        )
        review.tap()
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor
    private func renovationReviewButton(_ app: XCUIApplication) -> XCUIElement {
        let byID = app.buttons["renovationReviewButton"]
        if byID.exists { return byID }
        let bySpoken = app.buttons["Open Blueprint Renovation. See what you gain, what resets, and what you keep."]
        if bySpoken.exists { return bySpoken }
        return app.buttons["Review"]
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
        let scroller = app.scrollViews.element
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
        if app.alerts.buttons["Got it"].waitForExistence(timeout: 0.5) {
            app.alerts.buttons["Got it"].tap()
            Thread.sleep(forTimeInterval: 0.3)
        }
        if app.buttons["Done"].waitForExistence(timeout: 1) {
            app.buttons["Done"].tap()
        } else if app.buttons["Close"].waitForExistence(timeout: 1) {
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
