//
//  AccessibilityLayoutUITests.swift
//  KeepInTouchUITests
//
//  #513 at AX 5 (and default size for the picker):
//  - item 3: the onboarding picker's bottom bar (count and Continue) must
//    not cover the last row once the list is scrolled to the end. Rows
//    scrolling under the glass bar mid-list is the system design, not a bug.
//  - item 1: Settings' "Notifications" stays on one line (no mid-word hyphen).
//  Reference shots: design/audits/2026-12-19-513-ax5/. Needs Contacts access granted
//  to the app on the simulator (`xcrun simctl privacy <udid> grant contacts
//  slavins.co.KeepInTouch`) and at least one contact (the stock simulator
//  contacts are enough); it skips otherwise. The UI target is not in the
//  shared scheme, so `xcodebuild -scheme StayInTouch` can't run it: use
//  Xcode's Test navigator.
//

import XCTest

final class AccessibilityLayoutUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testPickerToolbarClearsRows_AX5() throws {
        try assertPickerToolbarClearsRows(contentSize: "UICTContentSizeCategoryAccessibilityXXXL", name: "AX5")
    }

    @MainActor
    func testPickerToolbarClearsRows_defaultSize() throws {
        try assertPickerToolbarClearsRows(contentSize: "UICTContentSizeCategoryL", name: "Default")
    }

    /// #513 item 1: "Notifications" in Settings stays on one line at AX 5
    /// (no mid-word hyphen). Its row is measured against "Reset tips", a
    /// one-line button row.
    @MainActor
    func testSettingsNotificationsTitleOneLine_AX5() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-UIPreferredContentSizeCategoryName",
                                "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()

        // Through onboarding with nobody picked: Get started, Continue,
        // Skip, then the notifications step's Continue.
        let steps: [(String, TimeInterval)] = [("Get started", 10), ("Continue", 5), ("Skip", 10), ("Continue", 5)]
        for (title, timeout) in steps {
            let button = app.buttons[title]
            guard button.waitForExistence(timeout: timeout) else {
                attach(app, "Settings-stuck-at-\(title)")
                // Only the picker's Skip depends on Contacts access.
                if title == "Skip" {
                    throw XCTSkip("No picker list: grant Contacts access and add contacts on this simulator")
                }
                XCTFail("Onboarding step '\(title)' not found")
                return
            }
            button.tap()
        }

        // The system prompt shows only until it has been answered once on
        // this simulator, and onboarding ends only after it is answered.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 5) {
            allow.tap()
        }

        let settingsTab = app.tabBars.buttons["Settings"]
        if !settingsTab.waitForExistence(timeout: 10) {
            attach(app, "Settings-no-tab-bar")
            XCTFail("No Settings tab after onboarding")
            return
        }
        settingsTab.tap()

        // The row is the NavigationLink's button. Its height is measured
        // against "Reset tips", a one-line button row lower down. The List
        // loads rows lazily, so scroll in short drags until each shows.
        let notificationsHeight = rowHeight(app.buttons["Notifications"], in: app)
        attach(app, "AX5-settings")
        let oneLineHeight = rowHeight(app.buttons["Reset tips"], in: app)
        XCTAssertLessThanOrEqual(
            notificationsHeight, oneLineHeight + 1,
            "The Notifications row (\(notificationsHeight) pt) is taller than a one-line row (\(oneLineHeight) pt)"
        )
    }

    @MainActor
    private func rowHeight(_ row: XCUIElement, in app: XCUIApplication) -> CGFloat {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        for _ in 0..<15 where !(row.exists && row.isHittable) {
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        guard row.exists, row.isHittable else {
            attach(app, "row-not-found")
            XCTFail("Row not found: \(row)")
            return 0
        }
        return row.frame.height
    }

    // MARK: - Helpers

    @MainActor
    private func assertPickerToolbarClearsRows(contentSize: String, name: String) throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-UIPreferredContentSizeCategoryName", contentSize]
        app.launch()

        let getStarted = app.buttons["Get started"]
        guard getStarted.waitForExistence(timeout: 10) else {
            attach(app, "\(name)-no-onboarding")
            XCTFail("Onboarding did not appear")
            return
        }
        getStarted.tap()

        let allow = app.buttons["Continue"]
        XCTAssertTrue(allow.waitForExistence(timeout: 5))
        allow.tap()

        // The bar's controls: the count ("N of 12 free") and Skip/Continue.
        let count = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'free' OR label ENDSWITH 'selected'")).firstMatch
        guard count.waitForExistence(timeout: 10) else {
            attach(app, "\(name)-no-picker")
            throw XCTSkip("No picker list: grant Contacts access and add contacts on this simulator")
        }

        // Pick up to five people, as in the report ("5 of 12 free").
        var picked = 0
        var tappedNames = Set<String>()
        for _ in 0..<5 {
            guard let row = personRows(app).first(where: {
                $0.isHittable && !tappedNames.contains(rowName($0))
            }) else {
                app.swipeUp()
                continue
            }
            tappedNames.insert(rowName(row))
            row.tap()
            picked += 1
        }
        let continueButton = app.buttons[picked > 0 ? "Continue" : "Skip"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
        attach(app, "\(name)-picker-top")

        // Scrolled to the end, the last row ends above the bar's controls.
        // Swipe until the bottom row stops changing (any address book size).
        var lastSeen = ""
        for _ in 0..<30 {
            app.swipeUp(velocity: .fast)
            sleep(1)
            let bottom = personRows(app).max { $0.frame.maxY < $1.frame.maxY }.map(rowName) ?? ""
            if bottom == lastSeen { break }
            lastSeen = bottom
        }
        attach(app, "\(name)-picker-bottom")
        let barTop = min(count.frame.minY, continueButton.frame.minY)
        let last = try XCTUnwrap(personRows(app).max { $0.frame.maxY < $1.frame.maxY })
        XCTAssertLessThanOrEqual(last.frame.maxY, barTop,
                                 "Last row '\(rowName(last))' (maxY \(last.frame.maxY)) sits under the bar (top \(barTop))")
    }

    /// Person rows, not the question row or the letter headers (which are
    /// cells too): their text is a name, longer than one letter.
    @MainActor
    private func personRows(_ app: XCUIApplication) -> [XCUIElement] {
        app.cells.allElementsBoundByIndex.filter { cell in
            let name = rowName(cell)
            return name.count > 1 && !name.hasSuffix("?")
        }
    }

    @MainActor
    private func rowName(_ cell: XCUIElement) -> String {
        cell.staticTexts.firstMatch.exists ? cell.staticTexts.firstMatch.label : ""
    }

    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "\(name)-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }
}
