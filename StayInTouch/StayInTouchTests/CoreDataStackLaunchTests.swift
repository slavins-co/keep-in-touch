//
//  CoreDataStackLaunchTests.swift
//  KeepInTouchTests
//
//  #440 (B1): under `-uiTesting` the whole process shares one store, and that
//  store can carry the app through onboarding (it has the AppSettings row and
//  the starter frequencies), so no view model falls back to the on-disk store.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class CoreDataStackLaunchTests: XCTestCase {
    func testUITestingLaunch_usesInMemoryStore() {
        let stack = CoreDataStack.forLaunch(arguments: ["App", CoreDataStack.uiTestingArgument])

        let urls = stack.container.persistentStoreDescriptions.compactMap(\.url)
        XCTAssertEqual(urls, [URL(fileURLWithPath: "/dev/null")], "UI-test runs must never open the real store")
    }

    func testUITestingLaunch_storeHasSettingsAndStarterFrequencies() {
        let stack = CoreDataStack.forLaunch(arguments: ["App", CoreDataStack.uiTestingArgument])

        let settings = CoreDataAppSettingsRepository(context: stack.viewContext).fetch()
        XCTAssertNotNil(settings, "Onboarding and ContentView both read this row; without it onboarding can't complete")
        XCTAssertEqual(settings?.onboardingCompleted, false, "UI-test runs start at onboarding")
        XCTAssertFalse(
            CoreDataCadenceRepository(context: stack.viewContext).fetchAll().isEmpty,
            "Onboarding's frequency step needs the starter frequencies"
        )
    }

    /// Unit tests run inside the app, so a test that forgets to inject a store
    /// writes to `.shared`. Both app schemes pass `-uiTesting` to their test
    /// action, so that is never the data on the simulator.
    func testUnitTestRun_neverOpensTheRealStore() {
        let urls = CoreDataStack.shared.container.persistentStoreDescriptions.compactMap(\.url)
        XCTAssertEqual(
            urls, [URL(fileURLWithPath: "/dev/null")],
            "Unit tests are using the simulator's real data: the scheme's test action must pass -uiTesting"
        )
    }
}
