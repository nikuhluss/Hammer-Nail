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
        "05-workshop-trophies",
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
        Thread.sleep(forTimeInterval: 2)

        capture(name: scenes[0])

        openMenu(app)
        tapMenuOption(app, title: "Contractor Yard")
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[1])
        dismissSheet(app)

        openMenu(app)
        tapMenuOption(app, title: "Customize Workshop")
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[2])
        dismissCustomize(app)

        openMenu(app)
        tapMenuOption(app, title: "Contractor Yard")
        Thread.sleep(forTimeInterval: 1)
        let jobsTab = app.segmentedControls.buttons["Jobs"]
        if jobsTab.waitForExistence(timeout: 3) {
            jobsTab.tap()
            Thread.sleep(forTimeInterval: 1)
        }
        let renovation = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] %@", "Renovation")
        ).firstMatch
        if renovation.waitForExistence(timeout: 3) {
            renovation.tap()
            Thread.sleep(forTimeInterval: 1)
        }
        capture(name: scenes[3])
        dismissSheet(app)

        openMenu(app)
        tapMenuOption(app, title: "Workshop Trophy Shelf")
        Thread.sleep(forTimeInterval: 1)
        capture(name: scenes[4])
        dismissSheet(app)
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
