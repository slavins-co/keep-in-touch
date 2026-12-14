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
    private let lock = NSLock()
    private var _initializeCount = 0
    private var _terminateCount = 0
    private var _signals: [String] = []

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
}
