//
//  StayInTouchUITests.swift
//  KeepInTouchUITests
//
//  Created by Bradley Slavin on 2/2/26.
//

import XCTest

final class KeepInTouchUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Smoke check: app should render either onboarding or home. Home has
        // no visible title since #456, so the Home tab button stands in for it.
        let homeTab = app.tabBars.buttons["Home"]
        let getStartedButton = app.buttons["Get started"]
        let contactsPowerText = app.staticTexts["Contacts Power the App"]

        XCTAssertTrue(
            homeTab.waitForExistence(timeout: 5) ||
            getStartedButton.waitForExistence(timeout: 5) ||
            contactsPowerText.waitForExistence(timeout: 5)
        )
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
