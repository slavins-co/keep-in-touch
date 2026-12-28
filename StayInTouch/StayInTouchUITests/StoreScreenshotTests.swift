//
//  StoreScreenshotTests.swift
//  KeepInTouchUITests
//
//  Drives the App Store screenshot storyboard (#65) and writes one plain PNG
//  per frame to `KIT_SHOTS_DIR`. Run it with
//  `scripts/store-screenshots/shoot.sh`, which prepares the simulator; without
//  that variable every test skips.
//

import XCTest

final class StoreScreenshotTests: XCTestCase {
    private var outputDirectory = URL(fileURLWithPath: "/")
    @MainActor private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    override func setUpWithError() throws {
        continueAfterFailure = false
        guard let path = ProcessInfo.processInfo.environment["KIT_SHOTS_DIR"], !path.isEmpty else {
            throw XCTSkip("Run scripts/store-screenshots/shoot.sh")
        }
        outputDirectory = URL(fileURLWithPath: path, isDirectory: true)
    }

    // MARK: - In the app

    @MainActor
    func testAppScreens() throws {
        try appScreens(suffix: "", arguments: [])
    }

    /// The same screens at a larger Dynamic Type size, for frames that crop in
    /// close: the app's own type drawn bigger, so nothing is scaled up.
    @MainActor
    func testAppScreensLargeType() throws {
        try appScreens(suffix: "-xl", arguments: Self.largeType)
    }

    private static let largeType = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    @MainActor
    private func appScreens(suffix: String, arguments: [String]) throws {
        let app = launch(["-uiTesting", "-storeScreenshots"] + arguments)

        // 1. Home, "Reach out" populated.
        let hero = row("Sarah Collins", in: app)
        XCTAssertTrue(hero.waitForExistence(timeout: 20), "Home")
        try capture("01-home\(suffix)")

        // 2. Person detail: status, "For next time", the ledger.
        hero.tap()
        XCTAssertTrue(app.buttons["Log connection with Sarah Collins"].waitForExistence(timeout: 10), "Person detail")
        try capture("02-person\(suffix)")

        // 4b. The same person just after logging a call: the new postmark.
        app.buttons["Log connection with Sarah Collins"].tap()
        XCTAssertTrue(app.navigationBars["Log a connection"].waitForExistence(timeout: 10), "Log sheet from the person")
        Thread.sleep(forTimeInterval: 1)
        // The page behind has a Call button of its own; the sheet's is the later one.
        let calls = app.buttons.matching(identifier: "Call")
        calls.element(boundBy: calls.count - 1).tap()
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5), "Done")
        done.tap()
        XCTAssertTrue(app.navigationBars["Log a connection"].waitForNonExistence(timeout: 10), "Logged")
        Thread.sleep(forTimeInterval: 5)
        try capture("04b-logged\(suffix)")

        // 4. The log sheet, by the row's swipe: one gesture, then Done.
        app.terminate()
        app.launch()
        XCTAssertTrue(hero.waitForExistence(timeout: 20), "Home again")
        hero.swipeRight(velocity: .fast)
        let logAction = app.buttons["Log"].firstMatch
        let sheetBar = app.navigationBars["Log a connection"]
        if !sheetBar.waitForExistence(timeout: 3), logAction.exists { logAction.tap() }
        XCTAssertTrue(sheetBar.waitForExistence(timeout: 10), "Log sheet")
        Thread.sleep(forTimeInterval: 1)
        app.buttons["Call"].firstMatch.tap()
        try capture("04-log\(suffix)")

        // 6. Stats. 3b. Data & privacy.
        app.terminate()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        open("Stats & insights", in: app)
        XCTAssertTrue(app.staticTexts["Pace by frequency"].waitForExistence(timeout: 10), "Stats")
        app.buttons["90 days"].firstMatch.tap()
        try capture("06-stats\(suffix)")
        app.navigationBars.buttons.firstMatch.tap()
        open("Data & privacy", in: app)
        XCTAssertTrue(app.staticTexts["Privacy"].waitForExistence(timeout: 10), "Data & privacy")
        try capture("03b-data-privacy\(suffix)")
    }

    /// 3. The Contacts step with its two ways on. Contacts access must be
    /// denied first (`simctl privacy <udid> revoke contacts`).
    @MainActor
    func testOnboardingContacts() throws {
        let app = launch(["-uiTesting"])
        let start = app.buttons["Get started"]
        XCTAssertTrue(start.waitForExistence(timeout: 20), "Welcome")
        // A tap while the step slides in is lost, so try again.
        for _ in 0..<5 where start.exists {
            start.tap()
            if start.waitForNonExistence(timeout: 3) { break }
        }
        // The step before it, a third option for the slot.
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5), "Choose your people")
        try capture("03c-choose-people")
        let title = app.staticTexts["Keep In Touch starts with Contacts"]
        for _ in 0..<5 where !title.exists {
            app.buttons["Continue"].firstMatch.tap()
            if title.waitForExistence(timeout: 3) { break }
        }
        XCTAssertTrue(app.buttons["Try with sample data"].waitForExistence(timeout: 5), "Contacts step")
        XCTAssertTrue(app.buttons["Continue without contacts"].exists)
        try capture("03a-contacts")
    }

    /// The picker with people chosen, then the steps after it, through to the
    /// notification prompt, which it allows (the reminder frame needs that).
    /// Contacts access must be granted and the sample cards added first.
    @MainActor
    func testOnboardingPeople() throws {
        try onboarding(suffix: "", arguments: [])
    }

    @MainActor
    func testOnboardingPeopleLargeType() throws {
        try onboarding(suffix: "-xl", arguments: Self.largeType)
    }

    @MainActor
    private func onboarding(suffix: String, arguments: [String]) throws {
        let app = launch(["-uiTesting"] + arguments)
        let start = app.buttons["Get started"]
        XCTAssertTrue(start.waitForExistence(timeout: 20), "Welcome")
        try capture("00-welcome\(suffix)")
        for _ in 0..<5 where start.exists {
            start.tap()
            if start.waitForNonExistence(timeout: 3) { break }
        }
        let search = app.searchFields.firstMatch
        for _ in 0..<5 where !search.exists {
            app.buttons["Continue"].firstMatch.tap()
            if search.waitForExistence(timeout: 4) { break }
        }
        for name in ["Amelia Scott", "Ava Brooks", "Ben Wright", "Charlotte King"] {
            let row = app.staticTexts[name].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5), name)
            row.tap()
        }
        try capture("03d-picker\(suffix)")
        let prompt = springboard.buttons["Allow"].firstMatch
        for step in 1...8 {
            let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue' OR label BEGINSWITH 'Add ' OR label == 'Skip' OR label LIKE 'Don?t share'")).firstMatch
            guard next.waitForExistence(timeout: 5) else { break }
            next.tap()
            if prompt.waitForExistence(timeout: 2) {
                prompt.tap()
                break
            }
            try capture("03e-step\(step)\(suffix)")
        }
    }

    // MARK: - On the Home Screen

    /// Saves the sample people to the App Group store, which the widget and
    /// Shortcuts read (the other tests use a throwaway store).
    @MainActor
    private func seedSharedStore() {
        let app = launch(["-storeScreenshots"])
        XCTAssertTrue(row("Sarah Collins", in: app).waitForExistence(timeout: 20), "Seeded Home")
        Thread.sleep(forTimeInterval: 2)
    }

    /// 5. The medium widget, added from the gallery the way a person would.
    /// The script takes the picture afterwards, once this runner's own icon is
    /// off the Home Screen.
    @MainActor
    func testWidget() throws {
        seedSharedStore()
        XCUIDevice.shared.press(.home)
        let home = springboard
        Thread.sleep(forTimeInterval: 2)
        // Home returns to the page holding the app; again goes to the first.
        // The second page has the app's icon and room for the widget.
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 1)
        home.swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).press(forDuration: 2)
        record(home, "jiggle")
        // The gallery lists a new app only once the system has indexed it, and
        // only on opening, so open it again until it does.
        let result = home.cells.containing(NSPredicate(format: "label CONTAINS 'Keep In Touch'")).firstMatch
        for _ in 0..<6 where !result.exists {
            home.buttons["Edit"].firstMatch.tap()
            home.buttons["Add Widget"].firstMatch.tap()
            let search = home.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 10), "Widget gallery")
            search.tap()
            search.typeText("Keep In Touch")
            if result.waitForExistence(timeout: 4) { break }
            record(home, "gallery")
            home.buttons["Close"].firstMatch.tap()
            Thread.sleep(forTimeInterval: 3)
        }
        result.tap()
        Thread.sleep(forTimeInterval: 2)
        record(home, "sizes")
        home.swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 6)
        record(home, "placed")
        // Medium spans the page and has three rows; small shows only two.
        XCTAssertTrue(home.staticTexts["Liam Carter"].waitForExistence(timeout: 10), "The medium widget's third row")
    }

    /// 7. The Log Connection action that Siri and Shortcuts share, run from
    /// the app's page in Shortcuts. Not Siri itself: on the simulator it
    /// answers "Log a call with Sarah" with "I can't make a phone call".
    @MainActor
    func testShortcuts() throws {
        seedSharedStore()
        // Closed, so the status bar has no way back to it.
        XCUIApplication().terminate()
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        shortcuts.launch()
        let welcome = shortcuts.buttons["Continue"].firstMatch
        if welcome.waitForExistence(timeout: 5) { welcome.tap() }
        let back = shortcuts.buttons["BackButton"].firstMatch
        if back.waitForExistence(timeout: 5) { back.tap() }
        let page = shortcuts.collectionViews.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Keep In Touch'")).firstMatch
        let isListed = page.waitForExistence(timeout: 10)
        record(shortcuts, "library")
        XCTAssertTrue(isListed, "Keep In Touch in the Shortcuts library")
        page.tap()
        let title = shortcuts.staticTexts["Log Connection"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10), "Log Connection")
        Thread.sleep(forTimeInterval: 1)
        // The round button sits above its title, which does nothing.
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .withOffset(CGVector(dx: 0, dy: -35)).tap()
        let person = springboard.staticTexts["Ava Brooks"].firstMatch
        XCTAssertTrue(person.waitForExistence(timeout: 15), "Who to log")
        Thread.sleep(forTimeInterval: 1)
        person.tap()
        let logged = springboard.staticTexts["Logged a text with Ava Brooks."].firstMatch
        XCTAssertTrue(logged.waitForExistence(timeout: 10), "Confirmation")
        try capture("07-shortcuts")
        // Left up, the confirmation covers whatever opens next.
        springboard.buttons["Done"].firstMatch.tap()
    }

    // MARK: - Helpers

    /// Screen and element tree in the result bundle, for when a system screen
    /// changes and a step above needs new labels.
    @MainActor
    private func record(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .deleteOnSuccess
        add(shot)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "\(name)-tree"
        tree.lifetime = .deleteOnSuccess
        add(tree)
    }

    @MainActor
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    /// A register row: one element whose label starts with the name.
    @MainActor
    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// Scrolls Settings to a row and opens it.
    @MainActor
    private func open(_ title: String, in app: XCUIApplication) {
        let button = app.buttons[title].firstMatch
        for _ in 0..<8 where !(button.exists && button.isHittable) {
            app.swipeUp(velocity: .slow)
        }
        button.tap()
    }

    /// Waits for motion to settle, then writes the full screen.
    @MainActor
    private func capture(_ name: String) throws {
        Thread.sleep(forTimeInterval: 2)
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try png.write(to: outputDirectory.appendingPathComponent("\(name).png"))
    }
}
