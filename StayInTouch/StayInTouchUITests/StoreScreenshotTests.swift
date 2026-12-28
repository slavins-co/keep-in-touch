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

    /// Every app screen is taken at a larger Dynamic Type size: the frames crop
    /// in close, so the app draws its own type bigger and nothing is scaled up.
    private static let largeType = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    @MainActor
    func testAppScreens() throws {
        let app = launch(["-uiTesting", "-storeScreenshots"] + Self.largeType)

        // 1. Home, "Reach out" populated.
        let hero = row("Sarah Collins", in: app)
        XCTAssertTrue(hero.waitForExistence(timeout: 20), "Home")
        try capture("01-home")

        // 2. Person detail: status, "For next time", the ledger.
        hero.tap()
        XCTAssertTrue(app.buttons["Log connection with Sarah Collins"].waitForExistence(timeout: 10), "Person detail")
        try capture("02-person")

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
        try capture("04-logged")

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
        // At full height the sheet is opaque, so its rows read cleanly.
        sheetBar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)))
        try capture("04-log")

        // 6. Stats.
        app.terminate()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        open("Stats & insights", in: app)
        XCTAssertTrue(app.staticTexts["Pace by frequency"].waitForExistence(timeout: 10), "Stats")
        app.buttons["90 days"].firstMatch.tap()
        try capture("07-stats")
        // The mix of calls, texts and visits, and the total under it.
        app.swipeUp(velocity: .slow)
        Thread.sleep(forTimeInterval: 1)
        try capture("07-mix")
    }

    /// The picker with people chosen, then the steps after it, through to the
    /// notification prompt, which it allows (the reminder frame needs that).
    /// Contacts access must be granted and the sample cards added first.
    @MainActor
    func testOnboardingPeople() throws {
        let app = launch(["-uiTesting"] + Self.largeType)
        let start = app.buttons["Get started"]
        XCTAssertTrue(start.waitForExistence(timeout: 20), "Welcome")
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
        try capture("03-picker")
        let prompt = springboard.buttons["Allow"].firstMatch
        for _ in 1...8 {
            let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue' OR label BEGINSWITH 'Add ' OR label == 'Skip' OR label LIKE 'Don?t share'")).firstMatch
            guard next.waitForExistence(timeout: 5) else { break }
            // Wait for the prompt here: left alone, XCTest answers Don't Allow.
            let isLast = app.staticTexts["Get a nudge when it's time"].exists
            next.tap()
            if prompt.waitForExistence(timeout: isLast ? 15 : 1) {
                prompt.tap()
                return
            }
        }
        XCTFail("No notification prompt")
    }

    // MARK: - On the Home Screen

    /// Saves the sample people to the App Group store, which the widgets
    /// read (the other tests use a throwaway store).
    @MainActor
    private func seedSharedStore() {
        let app = launch(["-storeScreenshots"])
        XCTAssertTrue(row("Sarah Collins", in: app).waitForExistence(timeout: 20), "Seeded Home")
        Thread.sleep(forTimeInterval: 2)
    }

    /// 6. Three widgets on one Home Screen page, added from the gallery the way
    /// a person would: past due (medium and small) and birthdays (small). The
    /// script takes the picture afterwards, once this runner's own icon is off
    /// the Home Screen.
    @MainActor
    func testWidgets() throws {
        seedSharedStore()
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        // Home returns to the page holding the app; again goes to the first.
        // The second page has the app's icon and room for the widgets.
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 1)
        springboard.swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        // Gallery pages: past due small, medium, then birthdays small, medium.
        // Each new widget goes in front, so the top one is added last.
        addWidget(page: 2)
        addWidget(page: 0)
        addWidget(page: 1)
        Thread.sleep(forTimeInterval: 6)
        record(springboard, "placed")
        XCTAssertTrue(springboard.staticTexts["Mia"].waitForExistence(timeout: 10), "The birthday widget")
    }

    @MainActor
    private func addWidget(page: Int) {
        let home = springboard
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78)).press(forDuration: 2)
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
        for _ in 0..<page {
            home.swipeLeft()
            Thread.sleep(forTimeInterval: 1)
        }
        record(home, "sizes")
        home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
    }

    // MARK: - On the Lock Screen

    /// 5. The reminder the script has just delivered, on the Lock Screen.
    @MainActor
    func testLockScreenReminder() throws {
        showLockScreen()
        try capture("05-lock")
        // Opening it takes it off the Lock Screen for the next frame.
        springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Reach out'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 3)
    }

    /// 6. The two Lock Screen widgets, added in the system's own editor.
    @MainActor
    func testLockScreenWidgets() throws {
        seedSharedStore()
        showLockScreen()
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).press(forDuration: 1.5)
        let editor = XCUIApplication(bundleIdentifier: "com.apple.PosterBoard")
        let customize = editor.buttons["Customize"].firstMatch
        let isEditing = customize.waitForExistence(timeout: 10)
        record(editor, "switcher")
        XCTAssertTrue(isEditing, "Lock Screen switcher")
        customize.tap()
        let slot = editor.buttons["Add Widget"].firstMatch
        XCTAssertTrue(slot.waitForExistence(timeout: 10), "Lock Screen editor")
        Thread.sleep(forTimeInterval: 2)
        slot.tap()
        let app = editor.cells["Keep In Touch"].firstMatch
        XCTAssertTrue(app.waitForExistence(timeout: 10), "Lock Screen gallery")
        Thread.sleep(forTimeInterval: 1)
        app.tap()
        Thread.sleep(forTimeInterval: 2)
        record(editor, "lock-sizes")
        for size in ["Circular", "Rectangular"] {
            let widget = editor.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS %@", size)).firstMatch
            XCTAssertTrue(widget.waitForExistence(timeout: 5), size)
            widget.tap()
            Thread.sleep(forTimeInterval: 2)
        }
        // Closes the app's page, then the gallery, then saves.
        editor.descendants(matching: .any)["close"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1)
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        Thread.sleep(forTimeInterval: 2)
        record(editor, "lock-placed")
        editor.buttons["Done"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 3)
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 2)
        showLockScreen()
        try capture("06-lock")
    }

    /// Locks and wakes, so the Lock Screen is up and settled. The lock button
    /// has no public name in XCTest.
    @MainActor
    private func showLockScreen() {
        let press = NSSelectorFromString("pressLockButton")
        XCUIDevice.shared.perform(press)
        Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.perform(press)
        Thread.sleep(forTimeInterval: 3)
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
