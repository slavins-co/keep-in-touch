//
//  AnalyticsServiceTests.swift
//  StayInTouchTests
//
//  Locks in the analytics opt-out contract (#398): with analytics off the
//  SDK is never initialized, toggling off terminates it, toggling on starts it.
//

import XCTest
@testable import StayInTouch

private final class SpyAnalyticsClient: AnalyticsClient, @unchecked Sendable {
    let minimumRunTimeBeforeTerminate: TimeInterval
    private let lock = NSLock()
    private var _initializeCount = 0
    private var _terminateCount = 0
    private var _signals: [String] = []

    init(minimumRunTimeBeforeTerminate: TimeInterval = 0) {
        self.minimumRunTimeBeforeTerminate = minimumRunTimeBeforeTerminate
    }

    var initializeCount: Int { lock.withLock { _initializeCount } }
    var terminateCount: Int { lock.withLock { _terminateCount } }
    var signals: [String] { lock.withLock { _signals } }

    func initialize(appID: String) { lock.withLock { _initializeCount += 1 } }
    func terminate() { lock.withLock { _terminateCount += 1 } }
    func signal(_ name: String, parameters: [String: String]) { lock.withLock { _signals.append(name) } }
}

final class AnalyticsServiceTests: XCTestCase {
    private var spy: SpyAnalyticsClient!

    override func setUp() {
        super.setUp()
        spy = SpyAnalyticsClient()
    }

    override func tearDown() {
        AnalyticsService.resetForTesting()
        super.tearDown()
    }

    private func configure(storedEnabled: Bool) {
        AnalyticsService.configureForTesting(client: spy, storedEnabled: { storedEnabled })
    }

    func test_uiTestingLaunch_neverStartsSDKOrSends() {
        AnalyticsService.configureForTesting(
            client: spy,
            storedEnabled: { true },
            launchArguments: ["App", CoreDataStack.uiTestingArgument]
        )
        AnalyticsService.initialize()
        AnalyticsService.track("app.launched")
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 0, "UI-test runs must not start TelemetryDeck (#478)")
        XCTAssertEqual(spy.signals, [])
    }

    func test_initialize_whenStoredSettingOff_neverInitializesSDK() {
        configure(storedEnabled: false)
        AnalyticsService.initialize()
        XCTAssertEqual(spy.initializeCount, 0)
    }

    func test_initialize_whenStoredSettingOn_initializesSDKOnce() {
        configure(storedEnabled: true)
        AnalyticsService.initialize()
        AnalyticsService.initialize()
        XCTAssertEqual(spy.initializeCount, 1)
    }

    func test_track_whenOff_isNoOpAndNeverInitializes() {
        configure(storedEnabled: false)
        AnalyticsService.track("app.launched")
        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertTrue(spy.signals.isEmpty)
    }

    func test_track_whenOn_sendsSignal() {
        configure(storedEnabled: true)
        AnalyticsService.track("app.launched")
        XCTAssertEqual(spy.signals, ["app.launched"])
    }

    func test_updateEnabledFalse_terminatesSDKAndStopsSignals() {
        configure(storedEnabled: true)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        XCTAssertEqual(spy.terminateCount, 1)
        AnalyticsService.track("person.viewed")
        XCTAssertTrue(spy.signals.isEmpty)
    }

    func test_updateEnabledFalse_whenNeverInitialized_doesNotTerminate() {
        configure(storedEnabled: false)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        XCTAssertEqual(spy.terminateCount, 0)
    }

    func test_updateEnabledTrue_afterOffLaunch_initializesSDKAndSignals() {
        configure(storedEnabled: false)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 1)
        AnalyticsService.track("settings.analytics.toggled")
        XCTAssertEqual(spy.signals, ["settings.analytics.toggled"])
    }

    func test_updateEnabledTrue_whenAlreadyRunning_doesNotReinitialize() {
        configure(storedEnabled: true)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 1)
    }

    func test_updateEnabledFalse_insideStartupWindow_defersTerminateAndBlocksSignals() {
        let slowSpy = SpyAnalyticsClient(minimumRunTimeBeforeTerminate: 0.2)
        AnalyticsService.configureForTesting(client: slowSpy, storedEnabled: { true })
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        XCTAssertEqual(slowSpy.terminateCount, 0, "terminate must wait out the SDK startup window")
        AnalyticsService.track("person.viewed")
        XCTAssertTrue(slowSpy.signals.isEmpty)

        let terminated = expectation(description: "deferred terminate runs")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(slowSpy.terminateCount, 1)
            terminated.fulfill()
        }
        wait(for: [terminated], timeout: 2)
    }

    func test_toggleOffThenOn_insideStartupWindow_keepsSDKRunning() {
        let slowSpy = SpyAnalyticsClient(minimumRunTimeBeforeTerminate: 0.2)
        AnalyticsService.configureForTesting(client: slowSpy, storedEnabled: { true })
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        AnalyticsService.updateEnabled(true)

        let settled = expectation(description: "deferred terminate window passes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(slowSpy.terminateCount, 0)
            XCTAssertEqual(slowSpy.initializeCount, 1)
            settled.fulfill()
        }
        wait(for: [settled], timeout: 2)
        AnalyticsService.track("app.foregrounded")
        XCTAssertEqual(slowSpy.signals, ["app.foregrounded"])
    }
}
